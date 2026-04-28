package `in`.cdot.cdot_launcher_app

import android.app.ActivityManager
import android.content.Intent
import android.content.pm.PackageManager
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
