import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'managed_config_provider.dart';

/// The authentication method used for the current session.
enum SessionAuthMethod {
  /// Authenticated via local credentials (username/password).
  local,

  /// Authenticated via OIDC / Active Directory.
  oidc,
}

/// Tracks the SSO authentication session.
///
/// Once the user authenticates through the SSO screen, a session is created
/// that lasts for [SsoSession.duration]. While a valid session exists, apps
/// can be launched without re-authenticating. Once the session expires the
/// next app-launch tap will show the SSO screen again.
class SsoSession {
  SsoSession({
    required this.authenticatedAt,
    this.username = '',
    this.duration = const Duration(minutes: 1),
    this.authMethod = SessionAuthMethod.local,
    this.oidcAccessToken,
    this.oidcIdToken,
    this.oidcRefreshToken,
    this.oidcTokenExpiry,
  });

  final DateTime authenticatedAt;
  final String username;
  final Duration duration;
  final SessionAuthMethod authMethod;

  /// OIDC tokens — only populated when [authMethod] is [SessionAuthMethod.oidc].
  final String? oidcAccessToken;
  final String? oidcIdToken;
  final String? oidcRefreshToken;
  final DateTime? oidcTokenExpiry;

  bool get isValid =>
      DateTime.now().difference(authenticatedAt) < duration;

  DateTime get expiresAt => authenticatedAt.add(duration);

  /// For OIDC sessions, also check whether the access token has expired.
  bool get isOidcTokenValid {
    if (authMethod != SessionAuthMethod.oidc) return true;
    if (oidcTokenExpiry == null) return isValid;
    return DateTime.now().isBefore(oidcTokenExpiry!);
  }
}

/// Notifier that manages the SSO session lifecycle.
class SsoSessionNotifier extends StateNotifier<SsoSession?> {
  SsoSessionNotifier() : super(null);

  /// Returns `true` if the user has a valid (non-expired) SSO session.
  bool get isAuthenticated => state != null && state!.isValid;

  /// Creates a new session after successful local authentication.
  void login({
    required String username,
    Duration duration = const Duration(minutes: 1),
  }) {
    state = SsoSession(
      authenticatedAt: DateTime.now(),
      username: username,
      duration: duration,
      authMethod: SessionAuthMethod.local,
    );
  }

  /// Creates a new session after successful OIDC authentication.
  void loginOidc({
    required String username,
    required String accessToken,
    String? idToken,
    String? refreshToken,
    DateTime? tokenExpiry,
    Duration duration = const Duration(minutes: 1),
  }) {
    state = SsoSession(
      authenticatedAt: DateTime.now(),
      username: username,
      duration: duration,
      authMethod: SessionAuthMethod.oidc,
      oidcAccessToken: accessToken,
      oidcIdToken: idToken,
      oidcRefreshToken: refreshToken,
      oidcTokenExpiry: tokenExpiry,
    );
  }

  /// Clears the session, forcing re-authentication on next app launch.
  void logout() {
    state = null;
  }
}

/// The global SSO session provider.
final ssoSessionProvider =
    StateNotifierProvider<SsoSessionNotifier, SsoSession?>((ref) {
  return SsoSessionNotifier();
});
