import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  });

  final DateTime authenticatedAt;
  final String username;
  final Duration duration;

  bool get isValid =>
      DateTime.now().difference(authenticatedAt) < duration;

  DateTime get expiresAt => authenticatedAt.add(duration);
}

/// Notifier that manages the SSO session lifecycle.
class SsoSessionNotifier extends StateNotifier<SsoSession?> {
  SsoSessionNotifier() : super(null);

  /// Returns `true` if the user has a valid (non-expired) SSO session.
  bool get isAuthenticated => state != null && state!.isValid;

  /// Creates a new session after successful authentication.
  void login({required String username}) {
    state = SsoSession(
      authenticatedAt: DateTime.now(),
      username: username,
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
