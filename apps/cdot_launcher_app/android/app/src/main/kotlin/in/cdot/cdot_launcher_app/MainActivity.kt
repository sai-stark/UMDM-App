package `in`.cdot.cdot_launcher_app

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
import android.os.BatteryManager
import android.os.Build
import android.provider.Settings
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Host activity for the CDOT launcher. Exposes a single MethodChannel
 * (`cdot.launcher/platform`) that the Dart-side AndroidLauncherController
 * calls for real device state.
 *
 * Layer-1 surface only: enumerate launchable apps, launch them, read
 * battery + connectivity. No device-owner / kiosk work lives here.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "cdot.launcher/platform"

    private companion object {
        const val REQUEST_HOME_ROLE = 4719
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
                    else -> result.notImplemented()
                }
            }
    }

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
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openAppSettings(pkg: String): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(android.net.Uri.fromParts("package", pkg, null))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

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

    /**
     * Tries to enter lock-task mode. Without a device-owner allowlist this
     * falls back to the OS "Screen pinning" flow — the user sees a one-time
     * confirmation dialog. Returns false if the API threw (e.g. permission
     * missing, API level).
     */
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
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
        } else {
            @Suppress("DEPRECATION")
            am.isInLockTaskMode
        }
    }

    /**
     * Whether this package is currently the user's default Home app. Resolves
     * ACTION_MAIN + CATEGORY_HOME and compares the winning package to ours;
     * if Android returns the resolver activity (no default chosen) this
     * reports `false` so we prompt the user.
     */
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

    /**
     * Asks the OS to make us the default Home app. On API 29+ this is the
     * crisp RoleManager dialog ("Set CDOT Launcher as your default Home
     * app?"). On older devices we open Settings → Default apps → Home, which
     * is the only path Android exposes. Returns `true` if a UI was shown.
     */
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
