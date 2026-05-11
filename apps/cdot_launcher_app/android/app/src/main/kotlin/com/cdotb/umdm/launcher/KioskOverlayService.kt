package com.cdotb.umdm.launcher

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.IBinder
import android.os.Handler
import android.os.Looper
import android.text.InputType
import android.util.TypedValue
import android.view.Gravity
import android.graphics.PixelFormat
import android.view.View
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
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

        // ── SSO credentials & session ────────────────────────────────────
        private const val SSO_USERNAME = "mdm"
        private const val SSO_PASSWORD = "mdm123"
        private const val SSO_SESSION_DURATION_MS = 60_000L // 1 minute
        const val SSO_PREFS_NAME = "sso_session_prefs"
        const val SSO_PREFS_KEY_TIMESTAMP = "sso_authenticated_at"

        // ── Brand colours ────────────────────────────────────────────────
        // Keep in sync with the Flutter design-system tokens.
        private const val BRAND_PRIMARY = 0xFF1565C0.toInt()     // indigo-ish blue
        private const val BRAND_ON_PRIMARY = 0xFFFFFFFF.toInt()  // white
        private const val DANGER = 0xFFC62828.toInt()            // red-800
        private const val SURFACE_DARK = 0xF2_1E1E1E.toInt()     // near-black
        private const val SURFACE_CONTAINER = 0xFF2C2C2C.toInt() // dark grey
        private const val ON_SURFACE = 0xFFE0E0E0.toInt()        // light grey text
        private const val OUTLINE_VARIANT = 0xFF444444.toInt()
        private const val CORNER_RADIUS_DP = 24f
    }

    private lateinit var windowManager: WindowManager
    private var overlayView: View? = null
    private var pinDialogView: View? = null
    private var ssoAuthDialogView: View? = null
    private var targetPackage: String? = null
    private var isPinned = false

    // ── Managed configuration ────────────────────────────────────────────
    private lateinit var managedConfig: ManagedConfigManager

    // ── SSO session timer ────────────────────────────────────────────────
    private val handler = Handler(Looper.getMainLooper())
    private val sessionExpiryRunnable = Runnable { onSsoSessionExpired() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        managedConfig = ManagedConfigManager(this)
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
                startSsoSessionTimer()
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        cancelSsoSessionTimer()
        removeOverlay()
        removePinDialog()
        removeSsoAuthDialog()
        super.onDestroy()
    }

    // ── Overlay FAB ──────────────────────────────────────────────────────

    private fun showOverlay() {
        removeOverlay()
        val ctx = this

        // Pill-shaped container with icon + text
        val fab = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dpToPx(16), dpToPx(10), dpToPx(20), dpToPx(10))

            background = GradientDrawable().apply {
                cornerRadius = dpToPx(CORNER_RADIUS_DP).toFloat()
                setColor(BRAND_PRIMARY)
            }
            elevation = dpToPx(6).toFloat()
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setRoundRect(
                        0, 0, view.width, view.height,
                        dpToPx(CORNER_RADIUS_DP).toFloat()
                    )
                }
            }
            clipToOutline = true
        }

        val iconView = TextView(ctx).apply {
            text = "🔒"
            textSize = 16f
        }
        fab.addView(iconView)

        val labelView = TextView(ctx).apply {
            text = "Enter Kiosk"
            textSize = 14f
            setTextColor(BRAND_ON_PRIMARY)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setPadding(dpToPx(6), 0, 0, 0)
        }
        fab.addView(labelView)

        fab.setOnClickListener {
            if (isPinned) {
                showPinDialog()
            } else {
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
            x = dpToPx(16)
            y = dpToPx(24)
        }

        overlayView = fab
        windowManager.addView(fab, params)
    }

    private fun updateOverlay() {
        val fab = overlayView as? LinearLayout ?: return
        val iconView = fab.getChildAt(0) as? TextView ?: return
        val labelView = fab.getChildAt(1) as? TextView ?: return

        if (isPinned) {
            iconView.text = "🔓"
            labelView.text = "Unpin"
            (fab.background as? GradientDrawable)?.setColor(DANGER)
        } else {
            iconView.text = "🔒"
            labelView.text = "Enter Kiosk"
            (fab.background as? GradientDrawable)?.setColor(BRAND_PRIMARY)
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

        // Card container with rounded corners
        val container = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dpToPx(28), dpToPx(24), dpToPx(28), dpToPx(24))
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(16).toFloat()
                setColor(SURFACE_DARK)
                setStroke(dpToPx(1), OUTLINE_VARIANT)
            }
            elevation = dpToPx(12).toFloat()
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setRoundRect(
                        0, 0, view.width, view.height,
                        dpToPx(16).toFloat()
                    )
                }
            }
            clipToOutline = true
        }

        // Lock icon
        val lockIcon = TextView(ctx).apply {
            text = "🔓"
            textSize = 28f
            gravity = Gravity.CENTER
        }
        container.addView(lockIcon, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ))

        // Title
        val title = TextView(ctx).apply {
            text = "Enter PIN to unpin"
            textSize = 18f
            setTextColor(ON_SURFACE)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            gravity = Gravity.CENTER
        }
        container.addView(title, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(12) })

        // Subtitle
        val subtitle = TextView(ctx).apply {
            text = "Enter the 8-digit admin passcode"
            textSize = 13f
            setTextColor(0xFF9E9E9E.toInt())
            gravity = Gravity.CENTER
        }
        container.addView(subtitle, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(4) })

        // PIN input field with rounded background
        val pinField = EditText(ctx).apply {
            hint = "PIN"
            setHintTextColor(0xFF757575.toInt())
            setTextColor(ON_SURFACE)
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_VARIATION_PASSWORD
            textSize = 20f
            setPadding(dpToPx(16), dpToPx(12), dpToPx(16), dpToPx(12))
            gravity = Gravity.CENTER
            letterSpacing = 0.3f
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12).toFloat()
                setColor(SURFACE_CONTAINER)
                setStroke(dpToPx(1), OUTLINE_VARIANT)
            }
        }
        container.addView(pinField, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(20) })

        // Button row
        val btnRow = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
        }

        val cancelBtn = Button(ctx).apply {
            text = "Cancel"
            isAllCaps = false
            textSize = 14f
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setTextColor(ON_SURFACE)
            setPadding(dpToPx(20), dpToPx(10), dpToPx(20), dpToPx(10))
            minHeight = 0
            minimumHeight = 0
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12).toFloat()
                setColor(SURFACE_CONTAINER)
            }
            setOnClickListener { removePinDialog() }
        }
        btnRow.addView(cancelBtn, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { marginEnd = dpToPx(12) })

        val confirmBtn = Button(ctx).apply {
            text = "Unpin"
            isAllCaps = false
            textSize = 14f
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setTextColor(BRAND_ON_PRIMARY)
            setPadding(dpToPx(24), dpToPx(10), dpToPx(24), dpToPx(10))
            minHeight = 0
            minimumHeight = 0
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12).toFloat()
                setColor(DANGER)
            }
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

        container.addView(btnRow, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(24) })

        // Full-screen scrim wrapper
        val wrapper = FrameLayout(ctx).apply {
            setBackgroundColor(0x99_000000.toInt())
            addView(
                container,
                FrameLayout.LayoutParams(
                    dpToPx(320),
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

    // ── SSO session timer ────────────────────────────────────────────────

    private fun startSsoSessionTimer() {
        cancelSsoSessionTimer()
        saveSsoTimestamp()
        val timeoutMs = managedConfig.currentConfig.ssoSessionTimeoutSeconds * 1000L
        handler.postDelayed(sessionExpiryRunnable, timeoutMs)
    }

    private fun saveSsoTimestamp() {
        getSharedPreferences(SSO_PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putLong(SSO_PREFS_KEY_TIMESTAMP, System.currentTimeMillis())
            .apply()
    }

    private fun cancelSsoSessionTimer() {
        handler.removeCallbacks(sessionExpiryRunnable)
    }

    private fun onSsoSessionExpired() {
        showSsoAuthDialog()
    }

    // ── SSO Auth Dialog (session-expiry blocker) ─────────────────────────

    private fun showSsoAuthDialog() {
        removeSsoAuthDialog()
        val ctx = this

        // Card container
        val container = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dpToPx(28), dpToPx(24), dpToPx(28), dpToPx(24))
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(16).toFloat()
                setColor(SURFACE_DARK)
                setStroke(dpToPx(1), OUTLINE_VARIANT)
            }
            elevation = dpToPx(12).toFloat()
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setRoundRect(
                        0, 0, view.width, view.height,
                        dpToPx(16).toFloat()
                    )
                }
            }
            clipToOutline = true
        }

        // Shield icon
        val shieldIcon = TextView(ctx).apply {
            text = "\uD83D\uDEE1\uFE0F"  // 🛡️
            textSize = 28f
            gravity = Gravity.CENTER
        }
        container.addView(shieldIcon, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ))

        // Title
        val title = TextView(ctx).apply {
            text = "Session Expired"
            textSize = 18f
            setTextColor(ON_SURFACE)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            gravity = Gravity.CENTER
        }
        container.addView(title, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(12) })

        // Subtitle
        val subtitle = TextView(ctx).apply {
            text = "Please re-authenticate to continue"
            textSize = 13f
            setTextColor(0xFF9E9E9E.toInt())
            gravity = Gravity.CENTER
        }
        container.addView(subtitle, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(4) })

        // Username field
        val usernameField = EditText(ctx).apply {
            hint = "Username"
            setHintTextColor(0xFF757575.toInt())
            setTextColor(ON_SURFACE)
            inputType = InputType.TYPE_CLASS_TEXT
            textSize = 16f
            setPadding(dpToPx(16), dpToPx(12), dpToPx(16), dpToPx(12))
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12).toFloat()
                setColor(SURFACE_CONTAINER)
                setStroke(dpToPx(1), OUTLINE_VARIANT)
            }
        }
        container.addView(usernameField, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(20) })

        // Password field
        val passwordField = EditText(ctx).apply {
            hint = "Password"
            setHintTextColor(0xFF757575.toInt())
            setTextColor(ON_SURFACE)
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
            textSize = 16f
            setPadding(dpToPx(16), dpToPx(12), dpToPx(16), dpToPx(12))
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12).toFloat()
                setColor(SURFACE_CONTAINER)
                setStroke(dpToPx(1), OUTLINE_VARIANT)
            }
        }
        container.addView(passwordField, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(12) })

        // Error text (initially hidden)
        val errorText = TextView(ctx).apply {
            text = "Invalid credentials"
            textSize = 13f
            setTextColor(DANGER)
            gravity = Gravity.CENTER
            visibility = View.GONE
        }
        container.addView(errorText, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(8) })

        // Sign In button
        val signInBtn = Button(ctx).apply {
            text = "Sign In"
            isAllCaps = false
            textSize = 14f
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setTextColor(BRAND_ON_PRIMARY)
            setPadding(dpToPx(24), dpToPx(12), dpToPx(24), dpToPx(12))
            minHeight = 0
            minimumHeight = 0
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12).toFloat()
                setColor(BRAND_PRIMARY)
            }
            setOnClickListener {
                val user = usernameField.text.toString().trim()
                val pass = passwordField.text.toString()
                val cfg = managedConfig.currentConfig
                if (user == cfg.localUsername && pass == cfg.localPassword) {
                    removeSsoAuthDialog()
                    startSsoSessionTimer() // restart session timer
                } else {
                    errorText.visibility = View.VISIBLE
                    usernameField.text.clear()
                    passwordField.text.clear()
                }
            }
        }
        container.addView(signInBtn, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dpToPx(20) })

        // Full-screen scrim wrapper — blocks all input
        val wrapper = FrameLayout(ctx).apply {
            setBackgroundColor(0xCC_000000.toInt())
            addView(
                container,
                FrameLayout.LayoutParams(
                    dpToPx(320),
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER,
                ),
            )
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

        ssoAuthDialogView = wrapper
        windowManager.addView(wrapper, params)
        usernameField.requestFocus()
    }

    private fun removeSsoAuthDialog() {
        ssoAuthDialogView?.let {
            try { windowManager.removeView(it) } catch (_: Exception) {}
        }
        ssoAuthDialogView = null
    }

    // ── Helpers ──────────────────────────────────────────────────────────

    private fun dpToPx(dp: Int): Int =
        (dp * resources.displayMetrics.density).toInt()

    private fun dpToPx(dp: Float): Int =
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
