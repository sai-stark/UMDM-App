package com.cdotb.umdm.companion

import android.app.AppOpsManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Native half of the GPS spoof detector.
 *
 * `Location.isFromMockProvider()` (surfaced to Dart as `position.isMocked`) is
 * the only spoof signal the Flutter plugin gives us, and it is the *easiest*
 * one to defeat — a Magisk/Xposed module that clears the mock flag on the
 * Location object leaves Dart with a fix that looks entirely genuine. So the
 * detector never relies on it alone: this channel reports the environment the
 * fix was produced in, which a spoofing app cannot hide without also hiding
 * itself from the package manager and the app-ops service.
 *
 * Everything here is read-only and cheap; it runs once per position acquisition.
 */
class LocationSpoofChannel(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.cdot.guard_device_track/location_spoof"
        private const val TAG = "SpoofDetect"

        /** Registers the handler on [messenger]. */
        fun register(messenger: BinaryMessenger, context: Context) {
            MethodChannel(messenger, CHANNEL).setMethodCallHandler(
                LocationSpoofChannel(context)
            )
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // One round trip for every native signal — the detector wants them
            // together anyway, and a single call keeps the per-fix cost down.
            "inspectEnvironment" -> {
                val watchlist = call.argument<List<String>>("packages") ?: emptyList()
                try {
                    result.success(inspect(watchlist))
                } catch (e: Exception) {
                    Log.e(TAG, "inspectEnvironment failed", e)
                    result.error("SPOOF_INSPECT_ERROR", e.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun inspect(watchlist: List<String>): Map<String, Any?> = mapOf(
        "mockLocationApps" to mockLocationApps(),
        "mockPermissionApps" to mockPermissionApps(),
        "legacyMockSettingEnabled" to legacyMockSettingEnabled(),
        "spoofAppsFound" to installedFrom(watchlist),
        "developerOptionsEnabled" to developerOptionsEnabled(),
        "sdkInt" to Build.VERSION.SDK_INT,
    )

    /**
     * Packages currently *selected* as the system's mock location provider
     * (Developer options → "Select mock location app").
     *
     * Marshmallow removed `ALLOW_MOCK_LOCATION`; the selection now lives in
     * app-ops as `OPSTR_MOCK_LOCATION`, which is where we read it from. A
     * non-empty result means the OS is willing to accept injected fixes right
     * now — the strongest signal available short of the mock flag itself.
     */
    private fun mockLocationApps(): List<String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return emptyList()

        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager
            ?: return emptyList()
        val pm = context.packageManager
        val found = mutableListOf<String>()

        for (app in installedApplications()) {
            // Our own package holds the op on some OEM builds; it is not a spoofer.
            if (app.packageName == context.packageName) continue
            val mode = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    appOps.unsafeCheckOpNoThrow(
                        AppOpsManager.OPSTR_MOCK_LOCATION, app.uid, app.packageName
                    )
                } else {
                    @Suppress("DEPRECATION")
                    appOps.checkOpNoThrow(
                        AppOpsManager.OPSTR_MOCK_LOCATION, app.uid, app.packageName
                    )
                }
            } catch (e: Exception) {
                // A package that disappeared mid-scan, or an OEM app-ops stub.
                continue
            }
            if (mode == AppOpsManager.MODE_ALLOWED) {
                found.add(app.packageName)
                Log.w(TAG, "mock location app active: ${label(pm, app.packageName)}")
            }
        }
        return found
    }

    /**
     * Packages that merely *declare* `ACCESS_MOCK_LOCATION`. Weaker than
     * [mockLocationApps] — declaring it is not the same as being selected — so
     * the Dart side scores it accordingly.
     */
    private fun mockPermissionApps(): List<String> {
        val pm = context.packageManager
        val found = mutableListOf<String>()
        for (app in installedApplications()) {
            if (app.packageName == context.packageName) continue
            val requested = try {
                pm.getPackageInfo(app.packageName, PackageManager.GET_PERMISSIONS)
                    .requestedPermissions
            } catch (e: PackageManager.NameNotFoundException) {
                null
            } catch (e: Exception) {
                null
            } ?: continue

            if (requested.any { it == "android.permission.ACCESS_MOCK_LOCATION" }) {
                found.add(app.packageName)
            }
        }
        return found
    }

    /** Pre-Marshmallow global switch. Absent (and always "0") on API 23+. */
    private fun legacyMockSettingEnabled(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) return false
        return try {
            @Suppress("DEPRECATION")
            Settings.Secure.getString(
                context.contentResolver, Settings.Secure.ALLOW_MOCK_LOCATION
            ) != "0"
        } catch (e: Exception) {
            false
        }
    }

    /**
     * Which of the known-spoofer [watchlist] packages are installed.
     *
     * Queried one by one rather than by scanning the installed list, so it
     * still works when package visibility is restricted to the `<queries>`
     * entries in the manifest.
     */
    private fun installedFrom(watchlist: List<String>): List<String> {
        val pm = context.packageManager
        val found = mutableListOf<String>()
        for (pkg in watchlist) {
            try {
                pm.getPackageInfo(pkg, 0)
                found.add(pkg)
                Log.w(TAG, "known spoofing app installed: $pkg")
            } catch (e: PackageManager.NameNotFoundException) {
                // Not installed — the ordinary case.
            } catch (e: Exception) {
                // Visibility denied; treat as not installed rather than guessing.
            }
        }
        return found
    }

    /** Developer options being on is not itself spoofing — it is context. */
    private fun developerOptionsEnabled(): Boolean = try {
        Settings.Global.getInt(
            context.contentResolver,
            Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
            0
        ) != 0
    } catch (e: Exception) {
        false
    }

    private fun installedApplications() = try {
        context.packageManager.getInstalledApplications(0)
    } catch (e: Exception) {
        Log.w(TAG, "getInstalledApplications failed: ${e.message}")
        emptyList()
    }

    private fun label(pm: PackageManager, pkg: String): String = try {
        "${pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0))} ($pkg)"
    } catch (e: Exception) {
        pkg
    }
}
