package com.cdotb.umdm.security

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

class CdotSecurityPlugin : FlutterPlugin {

    private var keystoreChannel: MethodChannel? = null
    private var keystoreService: KeystoreDpopService? = null

    private var appStateChannel: MethodChannel? = null
    private var appStateReporter: AppStateReporter? = null

    /** Managed config, provisioning state and SSAID — see [ManagedDeviceChannel]. */
    private var managedDeviceChannels: List<MethodChannel> = emptyList()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val keystore = KeystoreDpopService(binding.applicationContext)
        keystoreService = keystore
        keystoreChannel = MethodChannel(binding.binaryMessenger, CHANNEL_KEYSTORE).apply {
            setMethodCallHandler(keystore)
        }

        val appState = AppStateReporter(binding.applicationContext)
        appStateReporter = appState
        appStateChannel = MethodChannel(binding.binaryMessenger, CHANNEL_APP_STATES).apply {
            setMethodCallHandler(appState)
        }

        managedDeviceChannels = ManagedDeviceChannel.register(
            binding.binaryMessenger,
            binding.applicationContext,
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        keystoreChannel?.setMethodCallHandler(null)
        keystoreChannel = null
        keystoreService = null

        appStateChannel?.setMethodCallHandler(null)
        appStateChannel = null
        appStateReporter = null

        for (channel in managedDeviceChannels) channel.setMethodCallHandler(null)
        managedDeviceChannels = emptyList()
    }

    private companion object {
        const val CHANNEL_KEYSTORE = "com.cdotb.umdm.security/keystore"
        const val CHANNEL_APP_STATES = "com.cdotb.umdm.security/app_states"
    }
}
