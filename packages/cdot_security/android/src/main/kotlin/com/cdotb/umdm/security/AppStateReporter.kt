package com.cdotb.umdm.security

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.enterprise.feedback.KeyedAppState
import androidx.enterprise.feedback.KeyedAppStatesReporter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Bridges the Android KeyedAppStates feedback API to Flutter.
 *
 * The reporter ships state up to the device's DPC (Android Device Policy /
 * Microsoft Intune / etc.); the DPC then surfaces it to the EMM backend via
 * the Pub/Sub `APPLICATION_REPORT` topic. That topic is how the backend
 * discovers a freshly-issued `agent_uuid` (diagram steps 11→12→13).
 *
 * Severity must be one of the SEVERITY_* constants exposed by KeyedAppState.
 */
class AppStateReporter(
    private val context: Context,
) : MethodChannel.MethodCallHandler {

    private val executor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "cdot-appstate").apply { isDaemon = true }
    }
    private val main = Handler(Looper.getMainLooper())

    // Lazy so unit tests that never call into the channel don't have to
    // stand up Google Play services context.
    private val reporter: KeyedAppStatesReporter by lazy {
        KeyedAppStatesReporter.create(context.applicationContext)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "publishStates" -> dispatch(result) {
                publishStates(
                    states = call.arg("states"),
                    immediate = call.argument<Boolean>("immediate") ?: true,
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun dispatch(result: MethodChannel.Result, block: () -> Any?) {
        executor.execute {
            val outcome = runCatching { block() }
            main.post {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { e ->
                        result.error(e::class.java.simpleName, e.message, null)
                    },
                )
            }
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun publishStates(states: List<Map<String, Any?>>, immediate: Boolean): Int {
        require(states.isNotEmpty()) { "publishStates requires at least one state" }
        val built = states.map { entry ->
            val key = entry["key"] as? String
                ?: throw IllegalArgumentException("Missing 'key' in state entry")
            val data = entry["data"] as? String
                ?: throw IllegalArgumentException("Missing 'data' in state entry")
            val severity = (entry["severity"] as? Number)?.toInt()
                ?: KeyedAppState.SEVERITY_INFO
            val message = entry["message"] as? String
            KeyedAppState.builder()
                .setKey(key)
                .setData(data)
                .setSeverity(toAndroidSeverity(severity))
                .apply { if (message != null) setMessage(message) }
                .build()
        }
        if (immediate) {
            reporter.setStatesImmediate(built)
        } else {
            reporter.setStates(built)
        }
        return built.size
    }

    // Dart sends our own constants (0 = INFO, 1 = ERROR) so the Dart side
    // doesn't need to depend on AndroidX values. Map them here.
    private fun toAndroidSeverity(value: Int): Int = when (value) {
        1 -> KeyedAppState.SEVERITY_ERROR
        else -> KeyedAppState.SEVERITY_INFO
    }

    private inline fun <reified T> MethodCall.arg(name: String): T =
        argument<T>(name) ?: throw IllegalArgumentException("Missing argument: $name")
}
