package com.cdotb.umdm.launcher

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.RestrictionsManager
import android.os.Bundle

/**
 * Reads and observes Android Managed Configurations (App Restrictions)
 * pushed by an MDM server.
 *
 * Usage:
 * ```kotlin
 * val mgr = ManagedConfigManager(context)
 * val config = mgr.currentConfig          // snapshot
 * mgr.registerListener { newConfig -> … } // live updates
 * mgr.unregisterListener()                // cleanup
 * ```
 */
class ManagedConfigManager(private val context: Context) {

    /**
     * Data class holding every managed configuration key with its
     * resolved value (MDM-pushed or default).
     */
    data class LauncherManagedConfig(
        val ssoEnabled: Boolean = true,
        val ssoAuthMethod: String = "oidc",          // "local" | "oidc"
        val ssoSessionTimeoutSeconds: Int = 60,
        val oidcDiscoveryUrl: String = "https://cmdm.cdot.in/haami/realms/app_test/.well-known/openid-configuration",
        val oidcClientId: String = "test_client",
        val oidcRedirectUri: String = "cdot.launcher.oauth://oauth2redirect",
        val oidcScopes: String = "openid profile email",
        val localUsername: String = "mdm",
        val localPassword: String = "mdm123",
        val organizationName: String = "C-DOT",
        val configScope: String = "all",              // "all" | comma-separated pkg names
        val ssoMonitoredApps: String = "",             // comma-separated pkg names to monitor
        val adServerUrl: String = "ldap://ad.company.local:389",
        val adBaseDn: String = "DC=company,DC=local",
        val adBindDnPattern: String = "{username}@company.local",
    ) {
        /** Convert to a Flutter-friendly map for the MethodChannel. */
        fun toMap(): Map<String, Any?> = mapOf(
            "sso_enabled" to ssoEnabled,
            "sso_auth_method" to ssoAuthMethod,
            "sso_session_timeout_seconds" to ssoSessionTimeoutSeconds,
            "oidc_discovery_url" to oidcDiscoveryUrl,
            "oidc_client_id" to oidcClientId,
            "oidc_redirect_uri" to oidcRedirectUri,
            "oidc_scopes" to oidcScopes,
            "local_username" to localUsername,
            "local_password" to localPassword,
            "organization_name" to organizationName,
            "config_scope" to configScope,
            "sso_monitored_apps" to ssoMonitoredApps,
            "ad_server_url" to adServerUrl,
            "ad_base_dn" to adBaseDn,
            "ad_bind_dn_pattern" to adBindDnPattern,
        )
    }

    private val restrictionsManager: RestrictionsManager =
        context.getSystemService(Context.RESTRICTIONS_SERVICE) as RestrictionsManager

    private var receiver: BroadcastReceiver? = null
    private var onChangeListener: ((LauncherManagedConfig) -> Unit)? = null

    // ── Public API ────────────────────────────────────────────────────

    /** Returns the current managed configuration snapshot. */
    val currentConfig: LauncherManagedConfig
        get() = parseRestrictions(restrictionsManager.applicationRestrictions)

    /**
     * Registers a listener for restriction changes. The listener fires
     * immediately with the current config, then again whenever the MDM
     * pushes new values.
     */
    fun registerListener(listener: (LauncherManagedConfig) -> Unit) {
        unregisterListener()
        onChangeListener = listener
        receiver = object : BroadcastReceiver() {
            override fun onReceive(ctx: Context?, intent: Intent?) {
                listener(currentConfig)
            }
        }
        context.registerReceiver(
            receiver,
            IntentFilter(Intent.ACTION_APPLICATION_RESTRICTIONS_CHANGED),
        )
        // Fire immediately so the caller gets the current state.
        listener(currentConfig)
    }

    /** Unregisters the restriction-change listener, if any. */
    fun unregisterListener() {
        receiver?.let {
            try { context.unregisterReceiver(it) } catch (_: Exception) {}
        }
        receiver = null
        onChangeListener = null
    }

    // ── Parsing ───────────────────────────────────────────────────────

    private fun parseRestrictions(bundle: Bundle?): LauncherManagedConfig {
        if (bundle == null || bundle.isEmpty) return LauncherManagedConfig()
        return LauncherManagedConfig(
            ssoEnabled = bundle.getBoolean("sso_enabled", true),
            ssoAuthMethod = bundle.getString("sso_auth_method", "oidc") ?: "oidc",
            ssoSessionTimeoutSeconds = bundle.getInt("sso_session_timeout_seconds", 60),
            oidcDiscoveryUrl = bundle.getString("oidc_discovery_url", "") ?: "",
            oidcClientId = bundle.getString("oidc_client_id", "") ?: "",
            oidcRedirectUri = bundle.getString(
                "oidc_redirect_uri",
                "cdot.launcher.oauth://oauth2redirect",
            ) ?: "cdot.launcher.oauth://oauth2redirect",
            oidcScopes = bundle.getString("oidc_scopes", "openid profile email")
                ?: "openid profile email",
            localUsername = bundle.getString("local_username", "mdm") ?: "mdm",
            localPassword = bundle.getString("local_password", "mdm123") ?: "mdm123",
            organizationName = bundle.getString("organization_name", "C-DOT") ?: "C-DOT",
            configScope = bundle.getString("config_scope", "all") ?: "all",
            ssoMonitoredApps = bundle.getString("sso_monitored_apps", "") ?: "",
            adServerUrl = bundle.getString("ad_server_url", "ldap://ad.company.local:389") ?: "ldap://ad.company.local:389",
            adBaseDn = bundle.getString("ad_base_dn", "DC=company,DC=local") ?: "DC=company,DC=local",
            adBindDnPattern = bundle.getString("ad_bind_dn_pattern", "{username}@company.local") ?: "{username}@company.local",
        )
    }
}
