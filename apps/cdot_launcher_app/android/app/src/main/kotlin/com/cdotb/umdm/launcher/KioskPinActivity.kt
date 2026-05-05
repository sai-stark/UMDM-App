package com.cdotb.umdm.launcher

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.view.WindowManager

/**
 * Invisible helper activity whose sole purpose is to call
 * [startLockTask] / [stopLockTask] without flashing the launcher UI.
 *
 * **Enter kiosk flow:**
 * 1. [KioskOverlayService] starts this activity with [ACTION_PIN] +
 *    the target package name, using [Intent.FLAG_ACTIVITY_NEW_TASK].
 * 2. This activity creates a new task, calls [startLockTask] (pins the
 *    task), then launches the target app **without**
 *    [Intent.FLAG_ACTIVITY_NEW_TASK] — so it joins the same pinned task.
 * 3. We mark our own window as non-touchable so all input goes to the
 *    target app on top.
 * 4. The user sees the target app and cannot leave.
 *
 * **Back-press guard:**
 * If the user presses Back enough times to pop all the target app's
 * activities, [onResume] fires on us and we immediately re-launch the
 * target app — the user can never escape via Back.
 *
 * **Exit kiosk flow:**
 * 1. The overlay starts this activity again with [ACTION_UNPIN] +
 *    [Intent.FLAG_ACTIVITY_CLEAR_TOP], which pops the target-app
 *    activity and brings us back to the top of the pinned task.
 * 2. We call [stopLockTask] and [finish].
 */
class KioskPinActivity : Activity() {

    companion object {
        const val ACTION_PIN = "com.cdotb.umdm.launcher.PIN_APP"
        const val ACTION_UNPIN = "com.cdotb.umdm.launcher.UNPIN_APP"
        const val EXTRA_PACKAGE_NAME = "packageName"
    }

    /** The package we are pinning — saved so we can re-launch it. */
    private var pinnedPackage: String? = null

    /** True once we have successfully pinned. */
    private var isPinned = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Make our window non-touchable so touch input passes through to
        // the target app activity above us in the back-stack. We do NOT
        // set FLAG_NOT_FOCUSABLE — we need to receive key events (Back)
        // so we can swallow them and prevent the user from escaping.
        window.addFlags(
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
        )
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    /**
     * If the target app's activities are all popped (user pressed Back),
     * we become the foreground activity. Re-launch the target app
     * immediately so the user cannot escape via Back.
     */
    override fun onResume() {
        super.onResume()
        if (isPinned && pinnedPackage != null) {
            relaunchTarget()
        }
    }

    /** Swallow the Back button — the user must use the overlay Unpin. */
    @Suppress("OVERRIDE_DEPRECATION")
    override fun onBackPressed() {
        // Intentionally empty — do NOT call super.
        // Re-launch the target app in case something slipped through.
        if (isPinned && pinnedPackage != null) {
            relaunchTarget()
        }
    }

    private fun handleIntent(intent: Intent?) {
        when (intent?.action) {
            ACTION_PIN -> pinApp(intent.getStringExtra(EXTRA_PACKAGE_NAME))
            ACTION_UNPIN -> unpinApp()
            else -> finish()
        }
    }

    private fun pinApp(pkg: String?) {
        if (pkg == null) { finish(); return }
        pinnedPackage = pkg
        try {
            // Pin this task — it becomes the locked task.
            startLockTask()
            isPinned = true

            // Launch the target app WITHOUT FLAG_ACTIVITY_NEW_TASK so it
            // joins our pinned task. The user sees the app; we stay in
            // the back-stack behind it with a non-touchable window.
            relaunchTarget()

            // Tell the overlay to switch to "Unpin" mode.
            notifyOverlay(pinned = true)
        } catch (_: Throwable) {
            finish()
        }
    }

    /** Re-launch the pinned app on top of us. */
    private fun relaunchTarget() {
        val pkg = pinnedPackage ?: return
        val launch = packageManager.getLaunchIntentForPackage(pkg) ?: return
        launch.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        startActivity(launch)
    }

    private fun unpinApp() {
        isPinned = false
        pinnedPackage = null
        try {
            stopLockTask()
        } catch (_: Throwable) {}

        notifyOverlay(pinned = false)

        // Stop the overlay service entirely.
        stopService(Intent(this, KioskOverlayService::class.java))
        finish()
    }

    private fun notifyOverlay(pinned: Boolean) {
        try {
            val svc = Intent(this, KioskOverlayService::class.java).apply {
                action = KioskOverlayService.ACTION_KIOSK_STATE_CHANGED
                putExtra(KioskOverlayService.EXTRA_IS_PINNED, pinned)
            }
            startForegroundService(svc)
        } catch (_: Throwable) {}
    }
}
