package com.cdotb.umdm.companion

import android.app.admin.DevicePolicyManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.RestrictionsManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Parcelable
import android.os.StatFs
import android.provider.Settings
import android.util.Log
import androidx.enterprise.feedback.KeyedAppState
import androidx.enterprise.feedback.KeyedAppStatesReporter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val MDM_CHANNEL = "com.cdot.guard_device_track/mdm_config"
    private val STORAGE_CHANNEL = "com.cdot.guard_device_track/storage"
    private val MDM_FEEDBACK_CHANNEL = "com.cdot.guard_device_track/mdm_feedback"
    private val DELEGATE_CONFIG_CHANNEL = "com.cdot.guard_device_track/delegate_config"
    private val RESTRICTIONS_EVENT_CHANNEL = "com.cdot.guard_device_track/restrictions_changed"
    private val PROVISIONING_TAG = "Provisioning"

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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── GPS spoof detection — native environment signals ──────────────────
        LocationSpoofChannel.register(flutterEngine.dartExecutor.binaryMessenger, this)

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

        // ── MDM Managed Configurations ─────────────────────────
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MDM_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getManagedConfig" -> {
                    try {
                        val rm = getSystemService(Context.RESTRICTIONS_SERVICE)
                                as RestrictionsManager
                        val bundle = rm.applicationRestrictions
                        val map = mutableMapOf<String, Any?>()
                        bundle?.keySet()?.forEach { key -> map[key] = bundle.get(key) }
                        result.success(map)
                    } catch (e: Exception) {
                        result.error("MDM_ERROR", e.message, null)
                    }
                }

                // Detects whether this app is running inside a DPC-managed work
                // profile (profile owner) or on a fully-managed device (device
                // owner). This is the ground truth for "already enrolled" — it
                // holds even before managed-config credentials have propagated,
                // so the enrollment flow can be skipped entirely.
                "getProvisioningState" -> {
                    try {
                        val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE)
                                as DevicePolicyManager
                        val admins = dpm.activeAdmins ?: emptyList()
                        var profileOwner = false
                        var deviceOwner = false
                        for (admin in admins) {
                            val pkg = admin.packageName
                            val po = dpm.isProfileOwnerApp(pkg)
                            val dvo = dpm.isDeviceOwnerApp(pkg)
                            if (po) profileOwner = true
                            if (dvo) deviceOwner = true
                            Log.d(PROVISIONING_TAG, "activeAdmin pkg=$pkg profileOwner=$po deviceOwner=$dvo")
                        }
                        Log.d(
                            PROVISIONING_TAG,
                            "result adminCount=${admins.size} profileOwner=$profileOwner deviceOwner=$deviceOwner"
                        )
                        result.success(
                            mapOf(
                                "profileOwner" to profileOwner,
                                "deviceOwner" to deviceOwner
                            )
                        )
                    } catch (e: Exception) {
                        Log.e(PROVISIONING_TAG, "getProvisioningState failed", e)
                        result.error("PROVISIONING_ERROR", e.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }

        // ── Storage info — total & available internal storage ─
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            STORAGE_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getStorageInfo" -> {
                    try {
                        val stat = StatFs(Environment.getDataDirectory().path)
                        result.success(
                            mapOf(
                                "total"     to stat.blockCountLong * stat.blockSizeLong,
                                "available" to stat.availableBlocksLong * stat.blockSizeLong
                            )
                        )
                    } catch (e: Exception) {
                        result.error("STORAGE_ERROR", e.message, null)
                    }
                }

                // SSAID — a per-app-signing-key, per-device stable id. Survives
                // uninstall/reinstall (same signing key); only changes on factory
                // reset or a new user profile. Used to derive a stable agentId.
                "getAndroidId" -> {
                    try {
                        val ssaid = Settings.Secure.getString(
                            contentResolver,
                            Settings.Secure.ANDROID_ID
                        )
                        result.success(ssaid)
                    } catch (e: Exception) {
                        result.error("ANDROID_ID_ERROR", e.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }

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
