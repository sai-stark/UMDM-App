package com.cdotb.umdm.security

import android.app.admin.DevicePolicyManager
import android.content.Context
import android.os.Environment
import android.os.StatFs
import android.content.RestrictionsManager
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Managed-configuration, provisioning-state and device-identity reads.
 *
 * These live in the plugin rather than in `MainActivity` because they are
 * needed by the headless telemetry isolate as well as by the UI. The
 * background foreground service builds a `FlutterEngine` of its own, and that
 * engine only receives handlers registered by `GeneratedPluginRegistrant` —
 * anything wired up inside `MainActivity.configureFlutterEngine` simply does
 * not exist there. A boot-started service reading managed config through an
 * Activity-only channel would get `MissingPluginException`, fall back to the
 * built-in defaults, and quietly ignore every restriction the EMM pushed.
 *
 * Every call here uses the application context only — no Activity, no window —
 * which is what makes that possible.
 */
class ManagedDeviceChannel(context: Context) : MethodChannel.MethodCallHandler {

    private val context: Context = context.applicationContext

    companion object {
        const val CHANNEL_MDM_CONFIG = "com.cdot.guard_device_track/mdm_config"
        const val CHANNEL_STORAGE = "com.cdot.guard_device_track/storage"
        private const val TAG = "Provisioning"

        /** Registers both channels on [messenger]. */
        fun register(
            messenger: io.flutter.plugin.common.BinaryMessenger,
            context: Context,
        ): List<MethodChannel> {
            val handler = ManagedDeviceChannel(context)
            return listOf(CHANNEL_MDM_CONFIG, CHANNEL_STORAGE).map { name ->
                MethodChannel(messenger, name).apply { setMethodCallHandler(handler) }
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getManagedConfig" -> getManagedConfig(result)
            "getProvisioningState" -> getProvisioningState(result)
            "getStorageInfo" -> getStorageInfo(result)
            "getAndroidId" -> getAndroidId(result)
            else -> result.notImplemented()
        }
    }

    private fun getManagedConfig(result: MethodChannel.Result) {
        try {
            val rm = context.getSystemService(Context.RESTRICTIONS_SERVICE)
                    as RestrictionsManager
            val bundle = rm.applicationRestrictions
            val map = mutableMapOf<String, Any?>()
            bundle?.keySet()?.forEach { key -> map[key] = bundle.get(key) }
            result.success(map)
        } catch (e: Exception) {
            result.error("MDM_ERROR", e.message, null)
        }
    }

    /**
     * Detects whether this app runs inside a DPC-managed work profile (profile
     * owner) or on a fully-managed device (device owner). This is the ground
     * truth for "already enrolled" — it holds even before managed-config
     * credentials have propagated, and unlike an in-memory UI flag it is still
     * true on the first boot-started run, when no screen has been shown yet.
     */
    private fun getProvisioningState(result: MethodChannel.Result) {
        try {
            val dpm = context.getSystemService(Context.DEVICE_POLICY_SERVICE)
                    as DevicePolicyManager
            val admins = dpm.activeAdmins ?: emptyList()
            var profileOwner = false
            var deviceOwner = false
            for (admin in admins) {
                val pkg = admin.packageName
                val po = dpm.isProfileOwnerApp(pkg)
                val dvo = dpm.isDeviceOwnerApp(pkg)
                if (po) profileOwner = true
                if (dvo) deviceOwner = true
                Log.d(TAG, "activeAdmin pkg=$pkg profileOwner=$po deviceOwner=$dvo")
            }
            Log.d(
                TAG,
                "result adminCount=${admins.size} profileOwner=$profileOwner deviceOwner=$deviceOwner"
            )
            result.success(
                mapOf(
                    "profileOwner" to profileOwner,
                    "deviceOwner" to deviceOwner
                )
            )
        } catch (e: Exception) {
            Log.e(TAG, "getProvisioningState failed", e)
            result.error("PROVISIONING_ERROR", e.message, null)
        }
    }

    private fun getStorageInfo(result: MethodChannel.Result) {
        try {
            val stat = StatFs(Environment.getDataDirectory().path)
            result.success(
                mapOf(
                    "total" to stat.blockCountLong * stat.blockSizeLong,
                    "available" to stat.availableBlocksLong * stat.blockSizeLong
                )
            )
        } catch (e: Exception) {
            result.error("STORAGE_ERROR", e.message, null)
        }
    }

    /**
     * SSAID — a per-app-signing-key, per-device stable id. Survives
     * uninstall/reinstall (same signing key); only changes on factory reset or
     * a new user profile. Used to derive a stable `agentId`, so the headless
     * isolate must resolve the same value the UI does — otherwise a
     * boot-started handoff would fall back to a random id and register a second
     * agent for one device.
     */
    private fun getAndroidId(result: MethodChannel.Result) {
        try {
            val ssaid = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ANDROID_ID
            )
            result.success(ssaid)
        } catch (e: Exception) {
            result.error("ANDROID_ID_ERROR", e.message, null)
        }
    }
}
