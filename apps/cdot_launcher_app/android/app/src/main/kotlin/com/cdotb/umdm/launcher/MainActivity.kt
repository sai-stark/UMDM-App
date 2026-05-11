package com.cdotb.umdm.launcher

import android.app.ActivityManager
import android.app.role.RoleManager
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.Settings
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Host activity for the CDOT launcher. Exposes a single MethodChannel
 * (`cdot.launcher/platform`) that the Dart-side AndroidLauncherController
 * calls for real device state.
 *
 * Also manages [KioskOverlayService] — a floating "Enter Kiosk" FAB that
 * appears over every app launched from the grid. Screen-pinning itself is
 * handled by the transparent [KioskPinActivity].
 */
class MainActivity : FlutterActivity() {

    private val channelName = "cdot.launcher/platform"
    private val configEventChannelName = "cdot.launcher/config_events"

    private companion object {
        const val REQUEST_HOME_ROLE = 4719
        const val REQUEST_OVERLAY_PERMISSION = 4720
    }

    /** Package name of the last app launched from the grid. */
    private var lastLaunchedPackage: String? = null

    /** Managed configuration helper — reads MDM-pushed restrictions. */
    private var managedConfigManager: ManagedConfigManager? = null

    /** EventChannel sink for pushing config changes to Flutter. */
    private var configEventSink: EventChannel.EventSink? = null

    // ── Lifecycle ────────────────────────────────────────────────────────

    override fun onResume() {
        super.onResume()
        // When the user returns to the launcher, stop the overlay —
        // the FAB only makes sense while another app is in the foreground.
        if (!isInKiosk()) stopOverlayService()
    }

    // ── Method channel ──────────────────────────────────────────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── Managed Config EventChannel ──────────────────────────────
        managedConfigManager = ManagedConfigManager(this)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, configEventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    configEventSink = events
                    managedConfigManager?.registerListener { config ->
                        events?.success(config.toMap())
                    }
                }
                override fun onCancel(arguments: Any?) {
                    configEventSink = null
                    managedConfigManager?.unregisterListener()
                }
            })

        // ── MethodChannel ────────────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listLaunchableApps" -> result.success(listLaunchableApps())
                    "launchApp" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg.isNullOrEmpty()) {
                            result.error("ARG", "packageName required", null)
                        } else {
                            result.success(launchApp(pkg))
                        }
                    }
                    "openAppSettings" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg.isNullOrEmpty()) {
                            result.error("ARG", "packageName required", null)
                        } else {
                            result.success(openAppSettings(pkg))
                        }
                    }
                    "getBatteryPercent" -> result.success(batteryPercent())
                    "getWifiConnected" -> result.success(wifiConnected())
                    "getDeviceLabel" -> result.success(deviceLabel())
                    "enterKiosk" -> result.success(enterKiosk())
                    "exitKiosk" -> result.success(exitKiosk())
                    "isInKiosk" -> result.success(isInKiosk())
                    "isDefaultHome" -> result.success(isDefaultHome())
                    "requestDefaultHome" -> result.success(requestDefaultHome())
                    "requestOverlayPermission" -> {
                        result.success(requestOverlayPermission())
                    }
                    "hasOverlayPermission" -> {
                        result.success(Settings.canDrawOverlays(this))
                    }
                    "isSsoSessionValid" -> {
                        result.success(isSsoSessionValid())
                    }
                    "setSsoSession" -> {
                        setSsoSession()
                        result.success(true)
                    }
                    "getManagedConfig" -> {
                        result.success(managedConfigManager?.currentConfig?.toMap())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // ── App launching ───────────────────────────────────────────────────

    /**
     * Every activity registered as ACTION_MAIN + CATEGORY_LAUNCHER, minus
     * ourselves. Returns a list of maps — the Dart side decodes into a
     * ManagedApp list.
     */
    private fun listLaunchableApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }
        val self = packageName
        return resolved
            .filter { it.activityInfo.packageName != self }
            .map { info ->
                val label = info.loadLabel(pm).toString()
                mapOf(
                    "packageName" to info.activityInfo.packageName,
                    "name" to label,
                    "iconBytes" to drawableToPngBytes(info.loadIcon(pm)),
                )
            }
            .sortedBy { (it["name"] as String).lowercase() }
    }

    private fun launchApp(pkg: String): Boolean {
        val launch = packageManager.getLaunchIntentForPackage(pkg) ?: return false
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
        return try {
            startActivity(launch)
            lastLaunchedPackage = pkg
            // Start the overlay FAB if we have permission
            startOverlayService(pkg)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openAppSettings(pkg: String): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", pkg, null))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    // ── Overlay service lifecycle ───────────────────────────────────────

    private fun startOverlayService(pkg: String) {
        if (!Settings.canDrawOverlays(this)) return
        val intent = Intent(this, KioskOverlayService::class.java).apply {
            putExtra(KioskOverlayService.EXTRA_PACKAGE_NAME, pkg)
        }
        startForegroundService(intent)
    }

    private fun stopOverlayService() {
        stopService(Intent(this, KioskOverlayService::class.java))
    }

    // ── Device state ────────────────────────────────────────────────────

    private fun batteryPercent(): Int? {
        val bm = getSystemService(BATTERY_SERVICE) as? BatteryManager ?: return null
        val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        return if (pct < 0) null else pct
    }

    private fun wifiConnected(): Boolean {
        val cm = getSystemService(CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return false
        val network = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(network) ?: return false
        return caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    private fun deviceLabel(): String {
        return "${Build.MANUFACTURER} ${Build.MODEL}".trim()
    }

    // ── Kiosk (screen-pinning) for the launcher itself ──────────────────

    private fun enterKiosk(): Boolean {
        return try {
            startLockTask()
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun exitKiosk(): Boolean {
        return try {
            stopLockTask()
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun isInKiosk(): Boolean {
        val am = getSystemService(ACTIVITY_SERVICE) as? ActivityManager ?: return false
        return am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
    }

    // ── Default home ────────────────────────────────────────────────────

    private fun isDefaultHome(): Boolean {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolved: ResolveInfo? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.resolveActivity(
                    intent,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
            }
        val winner = resolved?.activityInfo?.packageName ?: return false
        return winner == packageName
    }

    private fun requestDefaultHome(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val rm = getSystemService(RoleManager::class.java)
            if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_HOME)) {
                if (rm.isRoleHeld(RoleManager.ROLE_HOME)) return true
                return try {
                    val intent = rm.createRequestRoleIntent(RoleManager.ROLE_HOME)
                    startActivityForResult(intent, REQUEST_HOME_ROLE)
                    true
                } catch (_: Throwable) {
                    openHomeSettings()
                }
            }
        }
        return openHomeSettings()
    }

    private fun openHomeSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_HOME_SETTINGS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    // ── Overlay permission ──────────────────────────────────────────────

    private fun requestOverlayPermission(): Boolean {
        if (Settings.canDrawOverlays(this)) return true
        return try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivityForResult(intent, REQUEST_OVERLAY_PERMISSION)
            true
        } catch (_: Throwable) {
            false
        }
    }

    // ── SSO session (shared with KioskOverlayService) ─────────────────

    private fun isSsoSessionValid(): Boolean {
        val prefs = getSharedPreferences(
            KioskOverlayService.SSO_PREFS_NAME, MODE_PRIVATE
        )
        val timestamp = prefs.getLong(KioskOverlayService.SSO_PREFS_KEY_TIMESTAMP, 0L)
        if (timestamp == 0L) return false
        val elapsed = System.currentTimeMillis() - timestamp
        return elapsed < 60_000L // 1 minute
    }

    private fun setSsoSession() {
        getSharedPreferences(KioskOverlayService.SSO_PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putLong(KioskOverlayService.SSO_PREFS_KEY_TIMESTAMP, System.currentTimeMillis())
            .apply()
    }

    // ── Utilities ───────────────────────────────────────────────────────

    private fun drawableToPngBytes(drawable: Drawable): ByteArray? {
        return try {
            val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                drawable.bitmap
            } else {
                val w = drawable.intrinsicWidth.coerceAtLeast(96)
                val h = drawable.intrinsicHeight.coerceAtLeast(96)
                val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bmp)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
                bmp
            }
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        } catch (_: Throwable) {
            null
        }
    }
}
