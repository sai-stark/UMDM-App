package com.cdotb.umdm.companion

import android.content.Context
import android.content.RestrictionsManager
import android.os.Environment
import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import androidx.enterprise.feedback.KeyedAppStatesReporter
import androidx.enterprise.feedback.KeyedAppState

class MainActivity : FlutterActivity() {

    private val MDM_CHANNEL = "com.cdot.guard_device_track/mdm_config"
    private val STORAGE_CHANNEL = "com.cdot.guard_device_track/storage"
    private val MDM_FEEDBACK_CHANNEL = "com.cdot.guard_device_track/mdm_feedback"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── MDM Managed Configurations ─────────────────────────
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MDM_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "getManagedConfig") {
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
            } else {
                result.notImplemented()
            }
        }

        // ── Storage info — total & available internal storage ─
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            STORAGE_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "getStorageInfo") {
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
            } else {
                result.notImplemented()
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
