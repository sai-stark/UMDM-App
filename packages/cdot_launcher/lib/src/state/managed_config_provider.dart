import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Authentication method for the SSO gate.
enum SsoAuthMethod {
  /// Local hardcoded credentials (username/password).
  local,

  /// OpenID Connect / Active Directory federation.
  oidc,

  /// Custom Active Directory (LDAP) without federation.
  ad,
}

/// Managed launcher configuration pushed by MDM via Android App Restrictions.
///
/// All fields have sensible defaults that match the values in
/// `app_restrictions.xml`, so the app works identically when no MDM
/// configuration has been pushed.
class ManagedLauncherConfig {
  const ManagedLauncherConfig({
    this.ssoEnabled = true,
    this.ssoAuthMethod = SsoAuthMethod.oidc,
    this.ssoSessionTimeoutSeconds = 60,
    this.oidcDiscoveryUrl = 'https://cmdm.cdot.in/haami/realms/app_test/.well-known/openid-configuration',
    this.oidcClientId = 'test_client',
    this.oidcRedirectUri = 'cdot.launcher.oauth://oauth2redirect',
    this.oidcScopes = 'openid profile email',
    this.localUsername = 'mdm',
    this.localPassword = 'mdm123',
    this.organizationName = 'C-DOT',
    this.configScope = 'all',
    this.ssoMonitoredApps = '',
    this.adServerUrl = 'ldap://ad.company.local:389',
    this.adBaseDn = 'DC=company,DC=local',
    this.adBindDnPattern = '{username}@company.local',
  });

  /// Whether the SSO gate is active at all.
  final bool ssoEnabled;

  /// Which authentication method the SSO screen should present.
  final SsoAuthMethod ssoAuthMethod;

  /// How long (in seconds) an authenticated session lasts.
  final int ssoSessionTimeoutSeconds;

  /// OIDC discovery endpoint URL.
  final String oidcDiscoveryUrl;

  /// OIDC application / client ID.
  final String oidcClientId;

  /// OIDC redirect URI for the callback.
  final String oidcRedirectUri;

  /// Space-separated OIDC scopes.
  final String oidcScopes;

  /// Local SSO username.
  final String localUsername;

  /// Local SSO password.
  final String localPassword;

  /// Organization name for branding.
  final String organizationName;

  /// `"all"` to gate every app, or a comma-separated list of package names.
  final String configScope;

  /// Comma-separated list of package names to monitor for SSO.
  /// When non-empty, takes priority over [configScope].
  final String ssoMonitoredApps;

  /// Custom AD / LDAP server URL.
  final String adServerUrl;

  /// Custom AD Base DN.
  final String adBaseDn;

  /// Custom AD bind DN pattern.
  final String adBindDnPattern;

  /// Duration helper for the session timeout.
  Duration get sessionDuration => Duration(seconds: ssoSessionTimeoutSeconds);

  /// Returns `true` if OIDC is fully configured (has discovery URL + client ID).
  bool get isOidcConfigured =>
      oidcDiscoveryUrl.isNotEmpty && oidcClientId.isNotEmpty;

  /// Returns `true` if the given [packageName] should be gated by SSO
  /// based on the current scope configuration.
  bool shouldGateApp(String packageName) {
    if (!ssoEnabled) return false;

    // If ssoMonitoredApps is set, it takes priority.
    if (ssoMonitoredApps.trim().isNotEmpty) {
      final monitored = ssoMonitoredApps
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      return monitored.contains(packageName);
    }

    // Fallback to configScope.
    if (configScope.trim().toLowerCase() == 'all') return true;
    final allowedPackages = configScope
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    return allowedPackages.contains(packageName);
  }

  /// Parse a platform map (from the MethodChannel / EventChannel) into
  /// a [ManagedLauncherConfig].
  factory ManagedLauncherConfig.fromMap(Map<Object?, Object?> map) {
    return ManagedLauncherConfig(
      ssoEnabled: map['sso_enabled'] as bool? ?? true,
      ssoAuthMethod: _parseAuthMethod(map['sso_auth_method']),
      ssoSessionTimeoutSeconds:
          map['sso_session_timeout_seconds'] as int? ?? 60,
      oidcDiscoveryUrl: map['oidc_discovery_url'] as String? ?? '',
      oidcClientId: map['oidc_client_id'] as String? ?? '',
      oidcRedirectUri: map['oidc_redirect_uri'] as String? ??
          'cdot.launcher.oauth://oauth2redirect',
      oidcScopes: map['oidc_scopes'] as String? ?? 'openid profile email',
      localUsername: map['local_username'] as String? ?? 'mdm',
      localPassword: map['local_password'] as String? ?? 'mdm123',
      organizationName: map['organization_name'] as String? ?? 'C-DOT',
      configScope: map['config_scope'] as String? ?? 'all',
      ssoMonitoredApps: map['sso_monitored_apps'] as String? ?? '',
      adServerUrl: map['ad_server_url'] as String? ?? 'ldap://ad.company.local:389',
      adBaseDn: map['ad_base_dn'] as String? ?? 'DC=company,DC=local',
      adBindDnPattern: map['ad_bind_dn_pattern'] as String? ?? '{username}@company.local',
    );
  }

  static SsoAuthMethod _parseAuthMethod(Object? value) {
    if (value is String) {
      if (value == 'oidc') return SsoAuthMethod.oidc;
      if (value == 'ad') return SsoAuthMethod.ad;
    }
    return SsoAuthMethod.local;
  }
}

/// Notifier that listens to MDM-pushed managed configuration changes
/// via the native `EventChannel`.
class ManagedConfigNotifier extends StateNotifier<ManagedLauncherConfig> {
  ManagedConfigNotifier() : super(const ManagedLauncherConfig()) {
    _init();
  }

  static const _methodChannel = MethodChannel('cdot.launcher/platform');
  static const _eventChannel = EventChannel('cdot.launcher/config_events');

  StreamSubscription<dynamic>? _subscription;

  Future<void> _init() async {
    // Get the initial snapshot.
    try {
      final result = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'getManagedConfig',
      );
      if (result != null) {
        state = ManagedLauncherConfig.fromMap(result);
      }
    } on Exception {
      // Non-fatal — keep defaults.
    }

    // Listen for live updates.
    _subscription = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is Map) {
          state = ManagedLauncherConfig.fromMap(
            event.cast<Object?, Object?>(),
          );
        }
      },
      onError: (_) {
        // Non-fatal — keep the last known config.
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

/// Global provider for the managed launcher configuration.
///
/// Emits [ManagedLauncherConfig] and automatically updates when the MDM
/// pushes new restriction values.
final managedConfigProvider =
    StateNotifierProvider<ManagedConfigNotifier, ManagedLauncherConfig>((ref) {
  return ManagedConfigNotifier();
});
