package com.cdotb.umdm.companion

import android.app.Activity
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.PersistableBundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Starts Android's own work-profile provisioning from the extras carried by an
 * enrollment QR code.
 *
 * An ordinary app cannot enroll a device itself. What it *can* do is act as the
 * provisioning initiator: `ACTION_PROVISION_MANAGED_PROFILE` asks the platform
 * to create the work profile and hand the named admin the enrollment token from
 * the QR. The system runs its own consent flow, so nothing here happens behind
 * the user's back.
 *
 * This is the short path, and the platform keeps it narrow. It needs all three
 * of: a QR carrying the full provisioning bundle, a device that allows another
 * managed profile, and — the constraint that rules out most enrollments — an
 * admin component belonging to *this* app, since Android refuses to let one app
 * install another as profile owner. A QR issued by the Android Management API
 * names Android Device Policy instead, so it takes the browser route.
 *
 * The caller falls back to opening the enrollment URL whenever [provision]
 * reports anything other than "provisioned".
 */
object WorkProfileProvisioningChannel {

    private const val CHANNEL = "com.cdot.guard_device_track/work_profile_provisioning"

    /** Prefix every key in the QR's provisioning bundle shares. */
    private const val EXTRA_PREFIX = "android.app.extra."

    private const val KEY_ADMIN_COMPONENT = "${EXTRA_PREFIX}PROVISIONING_DEVICE_ADMIN_COMPONENT_NAME"
    private const val KEY_ADMIN_PACKAGE = "${EXTRA_PREFIX}PROVISIONING_DEVICE_ADMIN_PACKAGE_NAME"
    private const val KEY_DOWNLOAD_LOCATION = "${EXTRA_PREFIX}PROVISIONING_DEVICE_ADMIN_PACKAGE_DOWNLOAD_LOCATION"
    private const val KEY_SIGNATURE_CHECKSUM = "${EXTRA_PREFIX}PROVISIONING_DEVICE_ADMIN_SIGNATURE_CHECKSUM"
    private const val KEY_ADMIN_EXTRAS_BUNDLE = "${EXTRA_PREFIX}PROVISIONING_ADMIN_EXTRAS_BUNDLE"

    /**
     * Request code the provisioning flow is started with.
     *
     * The code itself is arbitrary, but starting *for a result* is not:
     * `PreProvisioningActivity` reads `getCallingPackage()` to identify who
     * asked, and that is only non-null for `startActivityForResult`. Launched
     * with a plain `startActivity` the platform rejects the request outright
     * ("Calling package is null… invalid intent or calling package") and shows
     * the user its generic "contact your IT admin" screen.
     */
    private const val REQUEST_PROVISION = 0x0CD0

    /** Outcomes reported back to Dart. Mirrors `WorkProfileProvisioningOutcome`. */
    private const val STATUS_PROVISIONED = "provisioned"
    private const val STATUS_CANCELLED = "cancelled"
    private const val STATUS_FAILED = "failed"
    private const val STATUS_UNSUPPORTED = "unsupported"

    /**
     * The `provision` call still waiting on the platform's own flow to finish.
     *
     * Provisioning is a whole separate activity, so the method call cannot be
     * answered until it returns — the caller would otherwise be told "started"
     * and never learn whether a profile was actually created.
     */
    private var pendingResult: MethodChannel.Result? = null

    fun register(messenger: BinaryMessenger, activity: Activity) {
        // A fresh engine means any result held from a previous one can never be
        // delivered; drop it rather than replying on a dead channel later.
        pendingResult = null
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(isSupported(activity))
                "provision" -> provision(activity, call, result)
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Completes the pending `provision` call once Android's flow finishes.
     *
     * Returns true when the result belonged to us, so the host activity knows
     * not to pass it further down.
     */
    fun handleActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST_PROVISION) return false
        val pending = pendingResult ?: return true
        pendingResult = null
        val status = when (resultCode) {
            Activity.RESULT_OK -> STATUS_PROVISIONED
            Activity.RESULT_CANCELED -> STATUS_CANCELLED
            else -> STATUS_FAILED
        }
        // The engine can be gone by the time a long provisioning flow returns.
        try {
            pending.success(status)
        } catch (e: Exception) {
            // Nothing left to answer to.
        }
        return true
    }

    /**
     * Whether the platform would accept a managed-profile provisioning request
     * right now. False on a device that already has a work profile, on a
     * secondary user that cannot have one, and on builds without the managed
     * provisioning app.
     */
    private fun isSupported(activity: Activity): Boolean = try {
        val dpm = activity.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        dpm.isProvisioningAllowed(DevicePolicyManager.ACTION_PROVISION_MANAGED_PROFILE) &&
            Intent(DevicePolicyManager.ACTION_PROVISION_MANAGED_PROFILE)
                .resolveActivity(activity.packageManager) != null
    } catch (e: Exception) {
        false
    }

    @Suppress("UNCHECKED_CAST")
    private fun provision(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        val extras = call.argument<Map<String, Any?>>("extras")
        if (extras.isNullOrEmpty()) {
            result.error("INVALID_ARG", "extras is required", null)
            return
        }

        val admin = (extras[KEY_ADMIN_COMPONENT] as? String)
            ?.let { ComponentName.unflattenFromString(it) }
        val adminPackage = extras[KEY_ADMIN_PACKAGE] as? String

        // Without an admin the platform has nothing to hand the profile to.
        if (admin == null && adminPackage.isNullOrBlank()) {
            result.error(
                "NO_ADMIN",
                "QR carries no device admin component or package name",
                null,
            )
            return
        }

        // Android only lets an app provision *itself* as the profile owner.
        // `PreProvisioningActivityController` compares the calling package with
        // the admin the intent names and refuses anything else outright:
        //
        //   E ManagedProvisioning: Permission denied, calling package tried to
        //                          set a different package as owner.
        //   E ManagedProvisioning: invalid intent or calling package
        //
        // An enrollment QR from the Android Management API names Android Device
        // Policy, not this app, so the direct route cannot serve it — only the
        // enrollment URL can, which is what reporting "unsupported" asks for.
        // The exception the platform makes is for a caller that is already
        // device owner, which a companion app on a personal device is not.
        val requestedPackage = admin?.packageName ?: adminPackage
        if (requestedPackage != activity.packageName) {
            result.success(STATUS_UNSUPPORTED)
            return
        }

        if (!isSupported(activity)) {
            result.success(STATUS_UNSUPPORTED)
            return
        }

        if (pendingResult != null) {
            result.error(
                "IN_PROGRESS",
                "A provisioning request is already waiting on the platform",
                null,
            )
            return
        }

        val intent = Intent(DevicePolicyManager.ACTION_PROVISION_MANAGED_PROFILE)
        if (admin != null) {
            intent.putExtra(
                DevicePolicyManager.EXTRA_PROVISIONING_DEVICE_ADMIN_COMPONENT_NAME,
                admin,
            )
        } else {
            @Suppress("DEPRECATION")
            intent.putExtra(
                DevicePolicyManager.EXTRA_PROVISIONING_DEVICE_ADMIN_PACKAGE_NAME,
                adminPackage,
            )
        }

        // Lets the platform fetch Android Device Policy when it is not already
        // installed, and verifies the download against the QR's checksum.
        (extras[KEY_DOWNLOAD_LOCATION] as? String)?.takeIf { it.isNotBlank() }?.let {
            intent.putExtra(
                DevicePolicyManager.EXTRA_PROVISIONING_DEVICE_ADMIN_PACKAGE_DOWNLOAD_LOCATION,
                it,
            )
        }
        (extras[KEY_SIGNATURE_CHECKSUM] as? String)?.takeIf { it.isNotBlank() }?.let {
            intent.putExtra(
                DevicePolicyManager.EXTRA_PROVISIONING_DEVICE_ADMIN_SIGNATURE_CHECKSUM,
                it,
            )
        }

        // The enrollment token itself travels in the admin's private bundle.
        // This is what ties the new work profile to the right enterprise.
        (extras[KEY_ADMIN_EXTRAS_BUNDLE] as? Map<String, Any?>)?.let {
            intent.putExtra(
                DevicePolicyManager.EXTRA_PROVISIONING_ADMIN_EXTRAS_BUNDLE,
                toPersistableBundle(it),
            )
        }

        // Wi-Fi extras from the QR are deliberately dropped: the platform only
        // honours them while provisioning a whole device from the setup wizard,
        // and a work profile is created on a device that is already online.

        // Started for a result, and not only to hear the outcome: see
        // [REQUEST_PROVISION]. The platform refuses a caller it cannot name.
        try {
            pendingResult = result
            activity.startActivityForResult(intent, REQUEST_PROVISION)
        } catch (e: Exception) {
            pendingResult = null
            result.error("PROVISIONING_FAILED", e.message, null)
        }
    }

    /** Flattens the admin extras into the [PersistableBundle] the API requires. */
    private fun toPersistableBundle(map: Map<String, Any?>): PersistableBundle {
        val bundle = PersistableBundle()
        for ((key, value) in map) {
            when (value) {
                is String -> bundle.putString(key, value)
                is Boolean -> bundle.putBoolean(key, value)
                is Int -> bundle.putInt(key, value)
                is Long -> bundle.putLong(key, value)
                is Double -> bundle.putDouble(key, value)
                else -> { /* nested and unsupported types are not valid here */ }
            }
        }
        return bundle
    }
}
