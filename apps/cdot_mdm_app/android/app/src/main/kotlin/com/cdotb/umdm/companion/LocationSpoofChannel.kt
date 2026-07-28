package com.cdotb.umdm.companion

import android.app.AppOpsManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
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

        /** How long a package sweep stays good for. */
        private const val CACHE_MS = 60_000L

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

    /** Result of the last full scan, and when it was taken. */
    private var cached: Map<String, Any?>? = null
    private var cachedAt = 0L

    private fun inspect(watchlist: List<String>): Map<String, Any?> {
        // The package sweep is IPC-heavy and the telemetry loop asks for it
        // every polling interval. Nothing here changes without the user walking
        // through Settings, so a short cache costs no accuracy worth having.
        val now = SystemClock.elapsedRealtime()
        cached?.let { if (now - cachedAt < CACHE_MS) return it }

        val packages = scanPackages(watchlist)
        val result = packages + mapOf(
            "legacyMockSettingEnabled" to legacyMockSettingEnabled(),
            "developerOptionsEnabled" to developerOptionsEnabled(),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
        cached = result
        cachedAt = now
        return result
    }

    /**
     * One pass over the user-installed apps, collecting every package signal.
     *
     * **System apps are skipped deliberately.** `checkOpNoThrow(OPSTR_MOCK_LOCATION)`
     * returns `MODE_ALLOWED` for system and privileged packages on most builds
     * regardless of what the user selected in Developer options, and plenty of
     * preinstalled OEM apps still declare the legacy `ACCESS_MOCK_LOCATION`
     * permission. Including them meant a completely clean device reported an
     * active mock provider. A mock location app the user actually chose is, by
     * definition, one they installed.
     */
    private fun scanPackages(watchlist: List<String>): Map<String, Any?> {
        val pm = context.packageManager
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager

        val mockLocationApps = mutableListOf<String>()
        val mockPermissionApps = mutableListOf<String>()
        val spoofAppsFound = mutableListOf<String>()
        val watched = watchlist.toHashSet()

        for (app in installedApplications()) {
            val pkg = app.packageName
            if (pkg == context.packageName) continue
            if (isSystemApp(app)) continue

            if (watched.contains(pkg)) {
                spoofAppsFound.add(pkg)
                Log.w(TAG, "known spoofing app installed: $pkg")
            }

            // Only an app that declares the permission can be picked as the
            // system's mock location provider, so this gates the app-ops check
            // as well as standing as its own (weak) signal.
            if (!declaresMockPermission(pm, pkg)) continue
            mockPermissionApps.add(pkg)

            if (appOps != null && isMockOpAllowed(appOps, app)) {
                mockLocationApps.add(pkg)
                Log.w(TAG, "mock location app active: ${label(pm, pkg)}")
            }
        }

        // A watchlisted package the sweep could not see (package visibility, or
        // it hid itself from the installed list) is still worth asking for
        // directly by name.
        for (pkg in watchlist) {
            if (!spoofAppsFound.contains(pkg) && isInstalled(pm, pkg)) {
                spoofAppsFound.add(pkg)
                Log.w(TAG, "known spoofing app installed: $pkg")
            }
        }

        return mapOf(
            "mockLocationApps" to mockLocationApps,
            "mockPermissionApps" to mockPermissionApps,
            "spoofAppsFound" to spoofAppsFound,
        )
    }

    /** Preinstalled or a system app updated from Play — never a user's choice. */
    private fun isSystemApp(app: ApplicationInfo): Boolean =
        (app.flags and ApplicationInfo.FLAG_SYSTEM) != 0 ||
            (app.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0

    private fun declaresMockPermission(pm: PackageManager, pkg: String): Boolean {
        val requested = try {
            pm.getPackageInfo(pkg, PackageManager.GET_PERMISSIONS).requestedPermissions
        } catch (e: Exception) {
            null
        } ?: return false
        return requested.any { it == "android.permission.ACCESS_MOCK_LOCATION" }
    }

    /**
     * Whether [app] is the provider the OS will currently accept injected fixes
     * from. Marshmallow removed `ALLOW_MOCK_LOCATION`; the selection moved into
     * app-ops as `OPSTR_MOCK_LOCATION`.
     */
    private fun isMockOpAllowed(appOps: AppOpsManager, app: ApplicationInfo): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return try {
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_MOCK_LOCATION, app.uid, app.packageName
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_MOCK_LOCATION, app.uid, app.packageName
                )
            }
            mode == AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            // A package that disappeared mid-scan, or an OEM app-ops stub.
            false
        }
    }

    private fun isInstalled(pm: PackageManager, pkg: String): Boolean = try {
        pm.getPackageInfo(pkg, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    } catch (e: Exception) {
        // Visibility denied; treat as not installed rather than guessing.
        false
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
