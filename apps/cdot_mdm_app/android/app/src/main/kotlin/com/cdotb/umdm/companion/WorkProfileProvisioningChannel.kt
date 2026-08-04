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
 * to create the work profile and hand the named admin, Android Device Policy,
 * the enrollment token from the QR. The system runs its own consent flow, so
 * nothing here happens behind the user's back.
 *
 * This is the short path. It only works when the QR carried the full
 * provisioning bundle and the device allows a new managed profile; the caller
 * falls back to opening the enrollment URL in a browser whenever [provision]
 * reports false.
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

    fun register(messenger: BinaryMessenger, activity: Activity) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(isSupported(activity))
                "provision" -> provision(activity, call, result)
                else -> result.notImplemented()
            }
        }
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

        if (!isSupported(activity)) {
            result.success(false)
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

        try {
            activity.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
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
