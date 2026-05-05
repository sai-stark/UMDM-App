package com.cdotb.umdm.launcher

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.IBinder
import android.text.InputType
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import androidx.core.app.NotificationCompat

/**
 * Foreground service that draws a floating "Enter Kiosk" FAB over every app
 * launched from the CDOT launcher.
 *
 * When the user taps the FAB the service broadcasts [ACTION_ENTER_KIOSK] so
 * that [MainActivity] can pin the screen. Once pinned, the FAB switches to
 * an "Unpin" button with a passcode dialog.
 */
class KioskOverlayService : Service() {

    companion object {
        const val ACTION_ENTER_KIOSK = "com.cdotb.umdm.launcher.ENTER_KIOSK"
        const val ACTION_EXIT_KIOSK = "com.cdotb.umdm.launcher.EXIT_KIOSK"
        const val ACTION_KIOSK_STATE_CHANGED = "com.cdotb.umdm.launcher.KIOSK_STATE_CHANGED"
        const val EXTRA_PACKAGE_NAME = "packageName"
        const val EXTRA_IS_PINNED = "isPinned"

        private const val CHANNEL_ID = "kiosk_overlay_channel"
        private const val NOTIFICATION_ID = 9001
        private const val EXIT_PASSCODE = "12345678"
    }

    private lateinit var windowManager: WindowManager
    private var overlayView: View? = null
    private var pinDialogView: View? = null
    private var targetPackage: String? = null
    private var isPinned = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_KIOSK_STATE_CHANGED -> {
                isPinned = intent.getBooleanExtra(EXTRA_IS_PINNED, false)
                updateOverlay()
            }
            else -> {
                targetPackage = intent?.getStringExtra(EXTRA_PACKAGE_NAME)
                isPinned = false
                showOverlay()
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        removeOverlay()
        removePinDialog()
        super.onDestroy()
    }

    // ── Overlay FAB ──────────────────────────────────────────────────────

    private fun showOverlay() {
        removeOverlay()
        val ctx = this

        val fab = Button(ctx).apply {
            text = "🔒 Enter Kiosk"
            textSize = 13f
            setBackgroundColor(0xE6_1B5E20.toInt()) // dark green
            setTextColor(0xFF_FFFFFF.toInt())
            setPadding(32, 20, 32, 20)
            minHeight = 0
            minimumHeight = 0
            isAllCaps = false
        }

        fab.setOnClickListener {
            if (isPinned) {
                showPinDialog()
            } else {
                // Launch the transparent KioskPinActivity — it pins the
                // target app without ever showing the launcher UI.
                startActivity(Intent(this@KioskOverlayService, KioskPinActivity::class.java).apply {
                    action = KioskPinActivity.ACTION_PIN
                    putExtra(KioskPinActivity.EXTRA_PACKAGE_NAME, targetPackage)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                })
            }
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.END
            x = 24
            y = 48
        }

        overlayView = fab
        windowManager.addView(fab, params)
    }

    private fun updateOverlay() {
        val fab = overlayView as? Button ?: return
        if (isPinned) {
            fab.text = "🔓 Unpin"
            fab.setBackgroundColor(0xE6_B71C1C.toInt()) // dark red
        } else {
            fab.text = "🔒 Enter Kiosk"
            fab.setBackgroundColor(0xE6_1B5E20.toInt()) // dark green
        }
    }

    private fun removeOverlay() {
        overlayView?.let {
            try { windowManager.removeView(it) } catch (_: Exception) {}
        }
        overlayView = null
    }

    // ── PIN Dialog ───────────────────────────────────────────────────────

    private fun showPinDialog() {
        removePinDialog()
        val ctx = this

        val container = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xF2_212121.toInt())
            setPadding(64, 48, 64, 48)
        }

        val title = TextView(ctx).apply {
            text = "Enter PIN to unpin"
            textSize = 18f
            setTextColor(0xFF_FFFFFF.toInt())
            gravity = Gravity.CENTER
        }
        container.addView(title)

        val pinField = EditText(ctx).apply {
            hint = "PIN"
            setHintTextColor(0xFF_9E9E9E.toInt())
            setTextColor(0xFF_FFFFFF.toInt())
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_VARIATION_PASSWORD
            textSize = 20f
            setPadding(24, 16, 24, 16)
            setBackgroundColor(0xFF_333333.toInt())
        }
        val pinParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = 32 }
        container.addView(pinField, pinParams)

        val btnRow = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
        }
        val rowParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = 32 }

        val cancelBtn = Button(ctx).apply {
            text = "Cancel"
            isAllCaps = false
            setBackgroundColor(0xFF_424242.toInt())
            setTextColor(0xFF_FFFFFF.toInt())
            setOnClickListener { removePinDialog() }
        }
        btnRow.addView(cancelBtn, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { marginEnd = 16 })

        val confirmBtn = Button(ctx).apply {
            text = "Unpin"
            isAllCaps = false
            setBackgroundColor(0xFF_B71C1C.toInt())
            setTextColor(0xFF_FFFFFF.toInt())
            setOnClickListener {
                val entered = pinField.text.toString()
                if (entered == EXIT_PASSCODE) {
                    removePinDialog()
                    startActivity(Intent(ctx, KioskPinActivity::class.java).apply {
                        action = KioskPinActivity.ACTION_UNPIN
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    })
                } else {
                    Toast.makeText(ctx, "Incorrect PIN", Toast.LENGTH_SHORT).show()
                    pinField.text.clear()
                }
            }
        }
        btnRow.addView(confirmBtn)
        container.addView(btnRow, rowParams)

        val wrapper = FrameLayout(ctx).apply {
            setBackgroundColor(0x99_000000.toInt())
            addView(
                container,
                FrameLayout.LayoutParams(
                    dpToPx(300),
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER,
                ),
            )
            // Consume touches outside the dialog to prevent interaction
            setOnTouchListener { _, _ -> true }
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_DIM_BEHIND or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            dimAmount = 0.6f
        }

        pinDialogView = wrapper
        windowManager.addView(wrapper, params)
        pinField.requestFocus()
    }

    private fun removePinDialog() {
        pinDialogView?.let {
            try { windowManager.removeView(it) } catch (_: Exception) {}
        }
        pinDialogView = null
    }

    // ── Helpers ──────────────────────────────────────────────────────────

    private fun dpToPx(dp: Int): Int =
        (dp * resources.displayMetrics.density).toInt()

    private fun createNotificationChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Kiosk Overlay",
            NotificationManager.IMPORTANCE_LOW,
        ).apply { description = "Shows kiosk controls over launched apps" }
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
            .createNotificationChannel(channel)
    }

    private fun buildNotification(): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("CDOT Kiosk")
            .setContentText("Kiosk controls active")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
}
