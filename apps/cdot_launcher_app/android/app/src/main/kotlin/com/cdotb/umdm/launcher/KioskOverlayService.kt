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
        private const val TOKEN_VALIDATION_INTERVAL_MS = 30_000L // 30 seconds

        /** True while the service is alive. Guards against double startForegroundService(). */
        @Volatile
        @JvmStatic
        var isRunning = false
            private set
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

    // ── Periodic OIDC token validation (detects Keycloak session revocation) ──
    private lateinit var tokenValidationRunnable: Runnable

    private fun initTokenValidationRunnable() {
        tokenValidationRunnable = object : Runnable {
            override fun run() {
                android.util.Log.d("KioskOverlay", "Periodic validation triggered")
                val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
                val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"
                if (authMethod != "oidc") {
                    android.util.Log.d("KioskOverlay", "Not OIDC session, skipping validation")
                    return
                }

                val accessToken = prefs.getString("sso_access_token", null)
                val discoveryUrl = prefs.getString("sso_discovery_url", null)
                if (accessToken == null || discoveryUrl == null) {
                    android.util.Log.d("KioskOverlay", "Missing token/discoveryUrl, skipping")
                    return
                }

                Thread {
                    val valid = validateTokenWithUserinfo(discoveryUrl, accessToken)
                    android.util.Log.d("KioskOverlay", "Periodic validation result: valid=$valid")
                    handler.post {
                        if (!valid) {
                            android.util.Log.d("KioskOverlay", "Token revoked — triggering session expiry")
                            cancelSsoSessionTimer()
                            stopPeriodicTokenValidation()
                            onSsoSessionExpired()
                        } else {
                            // Still valid — schedule next check.
                            handler.postDelayed(tokenValidationRunnable, TOKEN_VALIDATION_INTERVAL_MS)
                        }
                    }
                }.start()
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        managedConfig = ManagedConfigManager(this)
        initTokenValidationRunnable()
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

                // Check if there's a valid SSO session right now.
                if (!isSsoSessionCurrentlyValid()) {
                    android.util.Log.d("KioskOverlay", "No valid local session — backgrounding app")
                    backgroundAppAndShowAuth()
                } else {
                    startSsoSessionTimer()

                    // For OIDC sessions, also validate against Keycloak immediately
                    // (not just after 30s). This catches revoked sessions right away.
                    val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
                    val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"
                    if (authMethod == "oidc") {
                        val accessToken = prefs.getString("sso_access_token", null)
                        val discoveryUrl = prefs.getString("sso_discovery_url", null)
                        if (accessToken != null && discoveryUrl != null) {
                            android.util.Log.d("KioskOverlay", "OIDC session — validating immediately with Keycloak")
                            Thread {
                                val valid = validateTokenWithUserinfo(discoveryUrl, accessToken)
                                android.util.Log.d("KioskOverlay", "Immediate OIDC validation result: $valid")
                                handler.post {
                                    if (!valid) {
                                        cancelSsoSessionTimer()
                                        onSsoSessionExpired()
                                    } else {
                                        startPeriodicTokenValidation()
                                    }
                                }
                            }.start()
                        } else {
                            android.util.Log.d("KioskOverlay", "OIDC config missing — backgrounding app")
                            backgroundAppAndShowAuth()
                        }
                    } else {
                        startPeriodicTokenValidation()
                    }
                }
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        cancelSsoSessionTimer()
        stopPeriodicTokenValidation()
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

        // For OIDC sessions, use the actual token expiry time.
        val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
        val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"

        val timeoutMs: Long
        if (authMethod == "oidc") {
            val expiryMs = prefs.getLong("sso_token_expiry_ms", 0L)
            if (expiryMs > 0L) {
                val remaining = expiryMs - System.currentTimeMillis()
                timeoutMs = remaining.coerceAtLeast(1000L) // at least 1s
            } else {
                timeoutMs = managedConfig.currentConfig.ssoSessionTimeoutSeconds * 1000L
            }
        } else {
            timeoutMs = managedConfig.currentConfig.ssoSessionTimeoutSeconds * 1000L
        }

        handler.postDelayed(sessionExpiryRunnable, timeoutMs)
    }

    private fun saveSsoTimestamp() {
        getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putLong(SSO_PREFS_KEY_TIMESTAMP, System.currentTimeMillis())
            .apply()
    }

    private fun cancelSsoSessionTimer() {
        handler.removeCallbacks(sessionExpiryRunnable)
    }

    /** Checks SharedPreferences for a valid SSO session (no network call). */
    private fun isSsoSessionCurrentlyValid(): Boolean {
        val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
        val timestamp = prefs.getLong(SSO_PREFS_KEY_TIMESTAMP, 0L)
        if (timestamp == 0L) return false

        val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"
        if (authMethod == "oidc") {
            val expiryMs = prefs.getLong("sso_token_expiry_ms", 0L)
            if (expiryMs > 0L) {
                return System.currentTimeMillis() < expiryMs
            }
        }

        val timeoutMs = managedConfig.currentConfig.ssoSessionTimeoutSeconds * 1000L
        val elapsed = System.currentTimeMillis() - timestamp
        return elapsed < timeoutMs
    }

    private fun startPeriodicTokenValidation() {
        stopPeriodicTokenValidation()
        val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
        val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"
        if (authMethod == "oidc") {
            handler.postDelayed(tokenValidationRunnable, TOKEN_VALIDATION_INTERVAL_MS)
        }
    }

    private fun stopPeriodicTokenValidation() {
        handler.removeCallbacks(tokenValidationRunnable)
    }

    /**
     * Validates an access token by calling the IdP's userinfo endpoint.
     * Returns true if valid (HTTP 200), false otherwise.
     * Must be called from a background thread.
     */
    private fun validateTokenWithUserinfo(discoveryUrl: String, accessToken: String): Boolean {
        return try {
            // Resolve userinfo endpoint from discovery.
            val discoveryConn = java.net.URL(discoveryUrl).openConnection() as java.net.HttpURLConnection
            discoveryConn.connectTimeout = 10_000
            discoveryConn.readTimeout = 10_000
            if (discoveryConn is javax.net.ssl.HttpsURLConnection) {
                discoveryConn.sslSocketFactory = createTrustAllSocketFactory()
                discoveryConn.hostnameVerifier = javax.net.ssl.HostnameVerifier { _, _ -> true }
            }
            val discoveryBody = discoveryConn.inputStream.bufferedReader().readText()
            discoveryConn.disconnect()

            val discoveryJson = org.json.JSONObject(discoveryBody)
            val userinfoEndpoint = discoveryJson.getString("userinfo_endpoint")

            // Call userinfo with the access token.
            val conn = java.net.URL(userinfoEndpoint).openConnection() as java.net.HttpURLConnection
            conn.connectTimeout = 10_000
            conn.readTimeout = 10_000
            if (conn is javax.net.ssl.HttpsURLConnection) {
                conn.sslSocketFactory = createTrustAllSocketFactory()
                conn.hostnameVerifier = javax.net.ssl.HostnameVerifier { _, _ -> true }
            }
            conn.setRequestProperty("Authorization", "Bearer $accessToken")

            val responseCode = conn.responseCode
            conn.disconnect()
            responseCode == 200
        } catch (_: Exception) {
            false
        }
    }

    private fun onSsoSessionExpired() {
        // For OIDC sessions, attempt to refresh the token before
        // showing the re-auth dialog.
        val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
        val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"

        if (authMethod == "oidc") {
            val refreshToken = prefs.getString("sso_refresh_token", null)
            val discoveryUrl = prefs.getString("sso_discovery_url", null)
            val clientId = prefs.getString("sso_client_id", null)

            if (refreshToken != null && discoveryUrl != null && clientId != null) {
                // Attempt token refresh in background thread.
                Thread {
                    val newTokens = attemptTokenRefresh(discoveryUrl, clientId, refreshToken)
                    handler.post {
                        if (newTokens != null) {
                            // Refresh succeeded — update stored tokens and restart timer.
                            updateStoredTokens(newTokens)
                            startSsoSessionTimer()
                        } else {
                            // Refresh failed — session revoked. Background app.
                            android.util.Log.d("KioskOverlay", "Token refresh failed — backgrounding app")
                            backgroundAppAndShowAuth()
                        }
                    }
                }.start()
                return
            }
        }

        backgroundAppAndShowAuth()
    }

    /**
     * Backgrounds the target app by bringing the launcher to the foreground,
     * passing the target package name so Flutter can auto-show the SSO
     * authentication screen for that specific app.
     */
    private fun backgroundAppAndShowAuth() {
        android.util.Log.d("KioskOverlay", "backgroundAppAndShowAuth: pkg=$targetPackage")

        // Bring the launcher to the foreground with the target package.
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra("SHOW_SSO_FOR_PKG", targetPackage ?: "")
        }
        startActivity(launchIntent)

        // Clean up timers and overlay views.
        // Don't call stopSelf() — the launcher's onResume() will stop
        // the service via stopOverlayService() once it's in the foreground.
        cancelSsoSessionTimer()
        stopPeriodicTokenValidation()
        removeOverlay()
        removeSsoAuthDialog()
    }

    /**
     * Attempts to refresh OIDC tokens by calling the token endpoint.
     * Returns the parsed JSON response on success, or null on failure.
     */
    private fun attemptTokenRefresh(
        discoveryUrl: String,
        clientId: String,
        refreshToken: String,
    ): Map<String, Any?>? {
        return try {
            // 1. Resolve the token endpoint from discovery.
            val discoveryConn = java.net.URL(discoveryUrl).openConnection() as java.net.HttpURLConnection
            discoveryConn.connectTimeout = 10_000
            discoveryConn.readTimeout = 10_000
            if (discoveryConn is javax.net.ssl.HttpsURLConnection) {
                discoveryConn.sslSocketFactory = createTrustAllSocketFactory()
                discoveryConn.hostnameVerifier = javax.net.ssl.HostnameVerifier { _, _ -> true }
            }
            val discoveryBody = discoveryConn.inputStream.bufferedReader().readText()
            discoveryConn.disconnect()

            val discoveryJson = org.json.JSONObject(discoveryBody)
            val tokenEndpoint = discoveryJson.getString("token_endpoint")

            // 2. POST to token endpoint with grant_type=refresh_token.
            val conn = java.net.URL(tokenEndpoint).openConnection() as java.net.HttpURLConnection
            conn.requestMethod = "POST"
            conn.doOutput = true
            conn.connectTimeout = 10_000
            conn.readTimeout = 10_000
            if (conn is javax.net.ssl.HttpsURLConnection) {
                conn.sslSocketFactory = createTrustAllSocketFactory()
                conn.hostnameVerifier = javax.net.ssl.HostnameVerifier { _, _ -> true }
            }
            conn.setRequestProperty("Content-Type", "application/x-www-form-urlencoded")

            val body = "grant_type=refresh_token&client_id=${java.net.URLEncoder.encode(clientId, "UTF-8")}&refresh_token=${java.net.URLEncoder.encode(refreshToken, "UTF-8")}"
            conn.outputStream.write(body.toByteArray())

            if (conn.responseCode != 200) {
                conn.disconnect()
                return null
            }

            val responseBody = conn.inputStream.bufferedReader().readText()
            conn.disconnect()

            val json = org.json.JSONObject(responseBody)
            val result = mutableMapOf<String, Any?>()
            result["access_token"] = json.optString("access_token", null)
            result["refresh_token"] = json.optString("refresh_token", null)
            result["id_token"] = json.optString("id_token", null)
            result["expires_in"] = if (json.has("expires_in")) json.getInt("expires_in") else null
            result
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Attempts OIDC ROPC authentication from the native session-expiry dialog.
     * Returns the token response on success, null on failure.
     */
    private fun attemptRopcAuth(
        discoveryUrl: String,
        clientId: String,
        username: String,
        password: String,
    ): Map<String, Any?>? {
        return try {
            val discoveryConn = java.net.URL(discoveryUrl).openConnection() as java.net.HttpURLConnection
            discoveryConn.connectTimeout = 10_000
            discoveryConn.readTimeout = 10_000
            if (discoveryConn is javax.net.ssl.HttpsURLConnection) {
                discoveryConn.sslSocketFactory = createTrustAllSocketFactory()
                discoveryConn.hostnameVerifier = javax.net.ssl.HostnameVerifier { _, _ -> true }
            }
            val discoveryBody = discoveryConn.inputStream.bufferedReader().readText()
            discoveryConn.disconnect()

            val discoveryJson = org.json.JSONObject(discoveryBody)
            val tokenEndpoint = discoveryJson.getString("token_endpoint")

            val conn = java.net.URL(tokenEndpoint).openConnection() as java.net.HttpURLConnection
            conn.requestMethod = "POST"
            conn.doOutput = true
            conn.connectTimeout = 10_000
            conn.readTimeout = 10_000
            if (conn is javax.net.ssl.HttpsURLConnection) {
                conn.sslSocketFactory = createTrustAllSocketFactory()
                conn.hostnameVerifier = javax.net.ssl.HostnameVerifier { _, _ -> true }
            }
            conn.setRequestProperty("Content-Type", "application/x-www-form-urlencoded")

            val body = "grant_type=password&client_id=${java.net.URLEncoder.encode(clientId, "UTF-8")}&username=${java.net.URLEncoder.encode(username, "UTF-8")}&password=${java.net.URLEncoder.encode(password, "UTF-8")}&scope=openid+profile+email"
            conn.outputStream.write(body.toByteArray())

            if (conn.responseCode != 200) {
                conn.disconnect()
                return null
            }

            val responseBody = conn.inputStream.bufferedReader().readText()
            conn.disconnect()

            val json = org.json.JSONObject(responseBody)
            val result = mutableMapOf<String, Any?>()
            result["access_token"] = json.optString("access_token", null)
            result["refresh_token"] = json.optString("refresh_token", null)
            result["id_token"] = json.optString("id_token", null)
            result["expires_in"] = if (json.has("expires_in")) json.getInt("expires_in") else null
            result
        } catch (_: Exception) {
            null
        }
    }

    /** Updates stored OIDC tokens in SharedPreferences. */
    private fun updateStoredTokens(tokens: Map<String, Any?>) {
        val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
        val editor = prefs.edit()
            .putLong(SSO_PREFS_KEY_TIMESTAMP, System.currentTimeMillis())

        (tokens["access_token"] as? String)?.let { editor.putString("sso_access_token", it) }
        (tokens["refresh_token"] as? String)?.let { editor.putString("sso_refresh_token", it) }
        (tokens["id_token"] as? String)?.let { editor.putString("sso_id_token", it) }
        (tokens["expires_in"] as? Int)?.let {
            editor.putLong("sso_token_expiry_ms", System.currentTimeMillis() + (it * 1000L))
        }

        editor.apply()
    }

    /** Creates an SSL socket factory that trusts all certificates (for dev/self-signed). */
    private fun createTrustAllSocketFactory(): javax.net.ssl.SSLSocketFactory {
        val trustManagers = arrayOf<javax.net.ssl.TrustManager>(object : javax.net.ssl.X509TrustManager {
            override fun getAcceptedIssuers(): Array<java.security.cert.X509Certificate> = arrayOf()
            override fun checkClientTrusted(chain: Array<java.security.cert.X509Certificate>, authType: String) {}
            override fun checkServerTrusted(chain: Array<java.security.cert.X509Certificate>, authType: String) {}
        })
        val sslContext = javax.net.ssl.SSLContext.getInstance("TLS")
        sslContext.init(null, trustManagers, java.security.SecureRandom())
        return sslContext.socketFactory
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
        }
        signInBtn.setOnClickListener {
            val user = usernameField.text.toString().trim()
            val pass = passwordField.text.toString()
            val prefs = getSharedPreferences(SSO_PREFS_NAME, MODE_PRIVATE)
            val authMethod = prefs.getString("sso_auth_method", "local") ?: "local"

            if (authMethod == "oidc") {
                // OIDC: authenticate against Keycloak via ROPC.
                val discoveryUrl = prefs.getString("sso_discovery_url", null)
                val clientId = prefs.getString("sso_client_id", null)

                if (discoveryUrl != null && clientId != null) {
                    signInBtn.isEnabled = false
                    signInBtn.text = "Signing in…"
                    Thread {
                        val tokens = attemptRopcAuth(discoveryUrl, clientId, user, pass)
                        handler.post {
                            if (tokens != null) {
                                updateStoredTokens(tokens)
                                removeSsoAuthDialog()
                                startSsoSessionTimer()
                            } else {
                                errorText.visibility = View.VISIBLE
                                errorText.text = "Authentication failed"
                                usernameField.text.clear()
                                passwordField.text.clear()
                                signInBtn.isEnabled = true
                                signInBtn.text = "Sign In"
                            }
                        }
                    }.start()
                } else {
                    // Fallback to local check if OIDC config is missing.
                    val cfg = managedConfig.currentConfig
                    if (user == cfg.localUsername && pass == cfg.localPassword) {
                        removeSsoAuthDialog()
                        startSsoSessionTimer()
                    } else {
                        errorText.visibility = View.VISIBLE
                        usernameField.text.clear()
                        passwordField.text.clear()
                    }
                }
            } else {
                // Local: check against managed config credentials.
                val cfg = managedConfig.currentConfig
                if (user == cfg.localUsername && pass == cfg.localPassword) {
                    removeSsoAuthDialog()
                    startSsoSessionTimer()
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
