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

    /** Pending SSO authentication target when returned from KioskOverlayService. */
    private var pendingSsoPackage: String? = null

    /** Managed configuration helper — reads MDM-pushed restrictions. */
    private var managedConfigManager: ManagedConfigManager? = null

    /** EventChannel sink for pushing config changes to Flutter. */
    private var configEventSink: EventChannel.EventSink? = null

    /** MethodChannel for communicating with Flutter. */
    private var methodChannel: MethodChannel? = null

    /** Handler for delayed overlay start — prevents crash during rapid lifecycle transitions. */
    private val lifecycleHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val overlayStartRunnable = Runnable {
        if (!isInKiosk()
            && Settings.canDrawOverlays(this)
            && !KioskOverlayService.isRunning) {
            val pkg = lastLaunchedPackage ?: "unknown"
            android.util.Log.d("CdotLauncher", "Delayed overlay start for pkg=$pkg")
            startOverlayService(pkg)
        }
    }

    // ── Lifecycle ────────────────────────────────────────────────────────

    override fun onResume() {
        super.onResume()
        // Cancel any pending delayed overlay start — the user is back on
        // the launcher (or the activity was just recreated).
        lifecycleHandler.removeCallbacks(overlayStartRunnable)
        // Stop any running overlay.
        if (!isInKiosk()) stopOverlayService()

        // If we were brought here because an app was backgrounded for SSO,
        // tell Flutter to show the auth screen for that package.
        val pkg = pendingSsoPackage
        if (pkg != null && pkg.isNotEmpty()) {
            pendingSsoPackage = null
            android.util.Log.d("CdotLauncher", "onResume — requesting SSO for pkg=$pkg")
            methodChannel?.invokeMethod("showSsoForPackage", mapOf("packageName" to pkg))
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val ssoPkg = intent.getStringExtra("SHOW_SSO_FOR_PKG")
        if (ssoPkg != null && ssoPkg.isNotEmpty()) {
            android.util.Log.d("CdotLauncher", "onNewIntent — SSO requested for pkg=$ssoPkg")
            pendingSsoPackage = ssoPkg
        }
    }

    override fun onPause() {
        super.onPause()
        // Schedule the overlay start with a 1.5s delay.
        // If onResume fires quickly (activity recreation, config change),
        // the delayed start is cancelled before startForegroundService is
        // called — preventing the ForegroundServiceDidNotStartInTime crash.
        if (!isInKiosk()) {
            lifecycleHandler.removeCallbacks(overlayStartRunnable) // clear stale
            lifecycleHandler.postDelayed(overlayStartRunnable, 1500)
        }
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
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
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
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as? Map<String, Any?>
                        setSsoSession(args)
                        result.success(true)
                    }
                    "getSsoSessionDetails" -> {
                        result.success(getSsoSessionDetails())
                    }
                    "clearSsoSession" -> {
                        clearSsoSession()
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
        try {
            startForegroundService(intent)
        } catch (e: Exception) {
            android.util.Log.e("CdotLauncher", "Failed to start overlay service: ${e.message}", e)
        }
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

        val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"
        if (authMethod == "oidc") {
            // For OIDC sessions, check the actual token expiry.
            val expiryMs = prefs.getLong("sso_token_expiry_ms", 0L)
            if (expiryMs > 0L) {
                return System.currentTimeMillis() < expiryMs
            }
        }

        // Local sessions: use the managed config timeout.
        val timeoutMs = (managedConfigManager?.currentConfig?.ssoSessionTimeoutSeconds ?: 60) * 1000L
        val elapsed = System.currentTimeMillis() - timestamp
        return elapsed < timeoutMs
    }

    private fun setSsoSession(args: Map<String, Any?>?) {
        val prefs = getSharedPreferences(KioskOverlayService.SSO_PREFS_NAME, MODE_PRIVATE)
        val editor = prefs.edit()
            .putLong(KioskOverlayService.SSO_PREFS_KEY_TIMESTAMP, System.currentTimeMillis())

        val authMethod = (args?.get("authMethod") as? String) ?: "local"
        editor.putString("sso_auth_method", authMethod)

        if (authMethod == "oidc") {
            val accessToken = args?.get("accessToken") as? String
            val refreshToken = args?.get("refreshToken") as? String
            val idToken = args?.get("idToken") as? String
            val tokenExpiry = args?.get("tokenExpiry") as? Int
            val discoveryUrl = args?.get("discoveryUrl") as? String
            val clientId = args?.get("clientId") as? String

            if (accessToken != null) editor.putString("sso_access_token", accessToken)
            if (refreshToken != null) editor.putString("sso_refresh_token", refreshToken)
            if (idToken != null) editor.putString("sso_id_token", idToken)
            if (discoveryUrl != null) editor.putString("sso_discovery_url", discoveryUrl)
            if (clientId != null) editor.putString("sso_client_id", clientId)
            if (tokenExpiry != null) {
                val expiryMs = System.currentTimeMillis() + (tokenExpiry * 1000L)
                editor.putLong("sso_token_expiry_ms", expiryMs)
            }
        } else {
            // Clear OIDC fields for local sessions.
            editor.remove("sso_access_token")
                .remove("sso_refresh_token")
                .remove("sso_id_token")
                .remove("sso_token_expiry_ms")
                .remove("sso_discovery_url")
                .remove("sso_client_id")
        }

        editor.apply()
    }

    private fun getSsoSessionDetails(): Map<String, Any?>? {
        val prefs = getSharedPreferences(
            KioskOverlayService.SSO_PREFS_NAME, MODE_PRIVATE
        )
        val timestamp = prefs.getLong(KioskOverlayService.SSO_PREFS_KEY_TIMESTAMP, 0L)
        if (timestamp == 0L) return null

        return mapOf(
            "authMethod" to (prefs.getString("sso_auth_method", "local") ?: "local"),
            "accessToken" to prefs.getString("sso_access_token", null),
            "refreshToken" to prefs.getString("sso_refresh_token", null),
            "idToken" to prefs.getString("sso_id_token", null),
            "tokenExpiryMs" to prefs.getLong("sso_token_expiry_ms", 0L).let {
                if (it > 0L) it else null
            },
            "discoveryUrl" to prefs.getString("sso_discovery_url", null),
            "clientId" to prefs.getString("sso_client_id", null),
            "timestamp" to timestamp,
        )
    }

    private fun clearSsoSession() {
        getSharedPreferences(KioskOverlayService.SSO_PREFS_NAME, MODE_PRIVATE)
            .edit()
            .clear()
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
