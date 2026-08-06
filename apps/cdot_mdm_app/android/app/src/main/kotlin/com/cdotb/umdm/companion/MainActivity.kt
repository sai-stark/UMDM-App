package com.cdotb.umdm.companion

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.admin.DevicePolicyManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.os.Parcelable
import androidx.enterprise.feedback.KeyedAppState
import androidx.enterprise.feedback.KeyedAppStatesReporter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val MDM_FEEDBACK_CHANNEL = "com.cdot.guard_device_track/mdm_feedback"
    private val DELEGATE_CONFIG_CHANNEL = "com.cdot.guard_device_track/delegate_config"
    private val RESTRICTIONS_EVENT_CHANNEL = "com.cdot.guard_device_track/restrictions_changed"

    /**
     * Channel the location foreground service posts its ongoing notification
     * to. Must match `AppConstants.trackingNotificationChannelId` in Dart.
     *
     * The background-service plugin only creates a channel of its own when no
     * id is configured, so this one is ours to create — and a foreground
     * service posting to a channel that does not exist shows no notification at
     * all, which would leave tracking running with no disclosure.
     *
     * Created here rather than from the service because it has to exist before
     * `startForeground` runs, and the service's own Dart isolate does not start
     * until after that. Channels persist once created, and the app must be
     * opened by hand at least once before the service can ever boot-start, so
     * doing it on the UI path is enough.
     */
    private val TRACKING_CHANNEL_ID = "cdot_umdm_tracking"

    // EventChannel sink — kept so the BroadcastReceiver can push events to Dart.
    private var restrictionsSink: EventChannel.EventSink? = null

    // Receiver fires whenever the DPC pushes a new managed config to any app.
    private val restrictionsChangedReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == Intent.ACTION_APPLICATION_RESTRICTIONS_CHANGED) {
                restrictionsSink?.success("restrictions_changed")
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createTrackingNotificationChannel()
    }

    /**
     * Work profile provisioning is started for a result, so its outcome lands
     * here rather than in a plugin. Everything else keeps going to Flutter.
     */
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (WorkProfileProvisioningChannel.handleActivityResult(requestCode, resultCode)) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    /**
     * IMPORTANCE_LOW: the notification must be visible for as long as tracking
     * runs, but it is a standing disclosure, not an alert — it should never
     * make a sound or peek over what the user is doing.
     */
    private fun createTrackingNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            TRACKING_CHANNEL_ID,
            getString(R.string.tracking_channel_name),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = getString(R.string.tracking_channel_description)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── GPS spoof detection — native environment signals ──────────────────
        LocationSpoofChannel.register(flutterEngine.dartExecutor.binaryMessenger, this)

        // ── Installed apps — package manager inventory + launcher icons ───────
        InstalledAppsChannel.register(flutterEngine.dartExecutor.binaryMessenger, this)

        // Work profile provisioning: enrollment QR to Android setup.
        WorkProfileProvisioningChannel.register(
            flutterEngine.dartExecutor.binaryMessenger,
            this,
        )

        // ── Delegate Config — read/write other apps' managed configs ──────────
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DELEGATE_CONFIG_CHANNEL
        ).setMethodCallHandler { call, result ->
            val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
            when (call.method) {
                "getAppRestrictions" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName.isNullOrBlank()) {
                        result.error("INVALID_ARG", "packageName is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        // null admin = delegate mode
                        val bundle = dpm.getApplicationRestrictions(null, packageName)
                        result.success(bundleToMap(bundle))
                    } catch (e: SecurityException) {
                        result.error("NOT_DELEGATE", "App is not a delegate for APP_RESTRICTIONS. Ensure DPC has called setDelegatedScopes.", e.message)
                    } catch (e: Exception) {
                        result.error("DELEGATE_ERROR", e.message, null)
                    }
                }
                "setAppRestrictions" -> {
                    val packageName = call.argument<String>("packageName")
                    @Suppress("UNCHECKED_CAST")
                    val configMap = call.argument<Map<String, Any?>>("config")
                    if (packageName.isNullOrBlank() || configMap == null) {
                        result.error("INVALID_ARG", "packageName and config are required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val bundle = mapToBundle(configMap)
                        // null admin = delegate mode
                        dpm.setApplicationRestrictions(null, packageName, bundle)
                        result.success(true)
                    } catch (e: SecurityException) {
                        result.error("NOT_DELEGATE", "App is not a delegate for APP_RESTRICTIONS.", e.message)
                    } catch (e: Exception) {
                        result.error("DELEGATE_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // ── Restrictions Changed — EventChannel stream to Dart ────────────────
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            RESTRICTIONS_EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                restrictionsSink = events
                val filter = IntentFilter(Intent.ACTION_APPLICATION_RESTRICTIONS_CHANGED)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    registerReceiver(restrictionsChangedReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
                } else {
                    registerReceiver(restrictionsChangedReceiver, filter)
                }
            }
            override fun onCancel(arguments: Any?) {
                restrictionsSink = null
                try { unregisterReceiver(restrictionsChangedReceiver) } catch (_: Exception) {}
            }
        })

        // Managed config (`mdm_config`), provisioning state and SSAID
        // (`storage`) are deliberately NOT registered here. They live in
        // `ManagedDeviceChannel` inside the cdot_security plugin, because the
        // headless telemetry service builds its own FlutterEngine and only
        // receives plugin-registered handlers — an Activity-scoped copy would
        // leave a boot-started run reading built-in defaults instead of the
        // EMM's managed configuration.

        // ── MDM Feedback — writes Play Integrity Token to Keyed App States ─────────
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MDM_FEEDBACK_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "reportDeviceId") {
                val token = call.argument<String>("token")
                if (token != null) {
                    try {
                        reportToMdm(token)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("FEEDBACK_ERROR", e.message, null)
                    }
                } else {
                    result.error("INVALID", "Token is null", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    // ── Bundle ↔ Map helpers ──────────────────────────────────────────────────

    /** Recursively converts an Android [Bundle] to a [Map] safe for MethodChannel. */
    private fun bundleToMap(bundle: Bundle?): Map<String, Any?> {
        if (bundle == null) return emptyMap()
        val map = mutableMapOf<String, Any?>()
        for (key in bundle.keySet()) {
            when (val value = bundle.get(key)) {
                is Bundle -> map[key] = bundleToMap(value)
                is Array<*> -> {
                    // Parcelable[] of Bundles (complex restriction arrays)
                    map[key] = value.map { item ->
                        if (item is Bundle) bundleToMap(item) else item
                    }
                }
                else -> map[key] = value
            }
        }
        return map
    }

    /** Recursively converts a [Map] from MethodChannel into an Android [Bundle]. */
    @Suppress("UNCHECKED_CAST")
    private fun mapToBundle(map: Map<String, Any?>): Bundle {
        val bundle = Bundle()
        for ((key, value) in map) {
            when (value) {
                is String  -> bundle.putString(key, value)
                is Boolean -> bundle.putBoolean(key, value)
                is Int     -> bundle.putInt(key, value)
                is Long    -> bundle.putLong(key, value)
                is Double  -> bundle.putDouble(key, value)
                is Map<*, *> -> bundle.putBundle(key, mapToBundle(value as Map<String, Any?>))
                is List<*> -> {
                    // List of nested maps (restriction arrays)
                    val bundles = value.filterIsInstance<Map<String, Any?>>().map { mapToBundle(it) }
                    bundle.putParcelableArray(key, bundles.toTypedArray<Parcelable>())
                }
                null -> { /* skip null values */ }
            }
        }
        return bundle
    }

    private fun reportToMdm(token: String) {
        val reporter = KeyedAppStatesReporter.create(context)
        val state = KeyedAppState.builder()
            .setKey("play_integrity_token")
            .setMessage(token)
            .setSeverity(KeyedAppState.SEVERITY_INFO)
            .build()

        // Silently sends the state to the local EMM DPC
        reporter.setStates(listOf(state))
    }
}
