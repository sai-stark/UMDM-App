package com.cdotb.umdm.companion

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * The device's own view of what is installed.
 *
 * The UEM console reports an inventory it last *synced*; the package manager
 * reports what is on the handset right now. The apps screen needs both — the
 * console list to show policy state, and this one to (a) render the real
 * launcher icon for a row and (b) name the packages the console has not caught
 * up with yet.
 *
 * Icons are deliberately not part of [listApps]: a fully-loaded device carries
 * 250+ packages and shipping every icon in one reply would push megabytes over
 * the channel before the first row paints. Dart asks for icons per package, as
 * rows scroll into view.
 *
 * The inventory calls are read-only. [openStore] and [launchApp] are the two
 * exceptions: they hand a work app off to the store that can install it, or to
 * the app itself. Neither installs anything here — installation stays with
 * managed Google Play, which is the only component holding the entitlement.
 *
 * Package visibility is covered by the QUERY_ALL_PACKAGES permission the
 * manifest already declares for spoof detection.
 */
class InstalledAppsChannel(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.cdot.guard_device_track/installed_apps"
        private const val TAG = "InstalledApps"

        /** Longest edge of a returned icon, in pixels. */
        private const val ICON_PX = 96

        /**
         * Managed Google Play. On an Android Enterprise device this is the
         * store that holds the work apps a profile marks AVAILABLE, so it is
         * tried by name before any generic `market://` resolution.
         */
        private const val PLAY_STORE_PACKAGE = "com.android.vending"

        /** Registers the handler on [messenger]. */
        fun register(messenger: BinaryMessenger, context: Context) {
            MethodChannel(messenger, CHANNEL).setMethodCallHandler(
                InstalledAppsChannel(context)
            )
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "listApps" -> {
                try {
                    result.success(listApps())
                } catch (e: Exception) {
                    Log.e(TAG, "listApps failed", e)
                    result.error("INSTALLED_APPS_ERROR", e.message, null)
                }
            }

            // One icon per call, so the list can render before any icon has
            // been decoded. Returns null when the package is not installed
            // here — the Dart side falls back to a monogram tile.
            "getIcon" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARG", "packageName is required", null)
                    return
                }
                result.success(iconFor(packageName))
            }

            // Hands a work app to the store that can install it. Returns which
            // store took it ("play", "store", "web") or null when the handset
            // has none, so Dart can say so instead of failing silently.
            "openStore" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARG", "packageName is required", null)
                    return
                }
                result.success(openStore(packageName))
            }

            // Opens an already-installed work app. False when the package has
            // no launcher activity — a background agent, for instance, which
            // there is genuinely nothing to open.
            "launchApp" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARG", "packageName is required", null)
                    return
                }
                result.success(launchApp(packageName))
            }

            else -> result.notImplemented()
        }
    }

    /**
     * Shows [packageName] in a store, most specific target first:
     *
     *  1. managed Google Play by name — the work catalogue lives there;
     *  2. any other handler of `market://` — a private enterprise store;
     *  3. the Play web listing, for a device with no store app at all.
     *
     * Returns the tag of whichever one accepted the intent, or null if none
     * did.
     */
    private fun openStore(packageName: String): String? {
        val market = Uri.parse("market://details?id=$packageName")

        val play = Intent(Intent.ACTION_VIEW, market).setPackage(PLAY_STORE_PACKAGE)
        if (start(play)) return "play"

        if (start(Intent(Intent.ACTION_VIEW, market))) return "store"

        val web = Intent(
            Intent.ACTION_VIEW,
            Uri.parse("https://play.google.com/store/apps/details?id=$packageName")
        )
        if (start(web)) return "web"

        Log.w(TAG, "no store could show $packageName")
        return null
    }

    /** Opens [packageName]'s launcher activity. False if it has none. */
    private fun launchApp(packageName: String): Boolean {
        val intent = context.packageManager.getLaunchIntentForPackage(packageName)
            ?: return false
        return start(intent)
    }

    /**
     * Starts [intent] from a context that may not be an Activity (the channel
     * is registered with the Activity today, but NEW_TASK keeps it correct if
     * that ever changes), reporting whether anything could handle it.
     */
    private fun start(intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (e: Exception) {
        Log.w(TAG, "startActivity failed: ${e.message}")
        false
    }

    /** Every installed package, with the metadata the apps screen renders. */
    private fun listApps(): List<Map<String, Any?>> {
        val pm = context.packageManager
        val packages = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledPackages(PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getInstalledPackages(0)
        }

        // A launch intent is the honest test for "the user can open this" —
        // far more reliable than the FLAG_SYSTEM bit, which also covers
        // updated system apps people use every day.
        val launchable = launchablePackages(pm)

        return packages.mapNotNull { info ->
            val appInfo: ApplicationInfo = info.applicationInfo ?: return@mapNotNull null
            val system = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0 &&
                (appInfo.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
            mapOf(
                "packageName" to info.packageName,
                "label" to pm.getApplicationLabel(appInfo).toString(),
                "versionName" to info.versionName,
                "versionCode" to versionCodeOf(info),
                "systemApp" to system,
                "launchable" to launchable.contains(info.packageName),
                "enabled" to appInfo.enabled,
                "firstInstallTime" to info.firstInstallTime,
                "lastUpdateTime" to info.lastUpdateTime
            )
        }
    }

    /** Packages owning an ACTION_MAIN + CATEGORY_LAUNCHER activity. */
    private fun launchablePackages(pm: PackageManager): Set<String> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }
        return resolved.map { it.activityInfo.packageName }.toSet()
    }

    @Suppress("DEPRECATION")
    private fun versionCodeOf(info: android.content.pm.PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
        else info.versionCode.toLong()

    /** PNG bytes for [packageName]'s icon, or null if it isn't installed here. */
    private fun iconFor(packageName: String): ByteArray? = try {
        drawableToPngBytes(context.packageManager.getApplicationIcon(packageName))
    } catch (_: PackageManager.NameNotFoundException) {
        null
    } catch (e: Exception) {
        Log.w(TAG, "icon for $packageName failed: ${e.message}")
        null
    }

    /** Rasterises a launcher drawable (adaptive included) to a small PNG. */
    private fun drawableToPngBytes(drawable: Drawable): ByteArray? {
        return try {
            val source = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                drawable.bitmap
            } else {
                val w = drawable.intrinsicWidth.coerceAtLeast(ICON_PX)
                val h = drawable.intrinsicHeight.coerceAtLeast(ICON_PX)
                val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bmp)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
                bmp
            }
            // Cap the payload: a row renders at 40dp, so anything past ICON_PX
            // is bytes nobody sees.
            val longest = maxOf(source.width, source.height)
            val bitmap = if (longest > ICON_PX) {
                val scale = ICON_PX.toFloat() / longest
                Bitmap.createScaledBitmap(
                    source,
                    (source.width * scale).toInt().coerceAtLeast(1),
                    (source.height * scale).toInt().coerceAtLeast(1),
                    true
                )
            } else {
                source
            }
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        } catch (_: Throwable) {
            null
        }
    }
}
