package `in`.cdot.security

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

class CdotSecurityPlugin : FlutterPlugin {

    private var keystoreChannel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        keystoreChannel = MethodChannel(binding.binaryMessenger, CHANNEL_KEYSTORE).apply {
            setMethodCallHandler(KeystoreDpopService())
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        keystoreChannel?.setMethodCallHandler(null)
        keystoreChannel = null
    }

    private companion object {
        const val CHANNEL_KEYSTORE = "in.cdot.security/keystore"
    }
}
