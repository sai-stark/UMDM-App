import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Why a request never made it to the server.
enum NetworkFailureKind {
  /// The device has no network path at all — airplane mode, Wi-Fi off, no
  /// mobile data. Established *before* the request goes out, so nothing waits.
  offline,

  /// A network path existed, but the server did not answer inside
  /// `http_timeout_sec`.
  timedOut,
}

/// Raised instead of spending a connect timeout on a request that cannot leave
/// the device, and in place of Dio's own timeout errors.
///
/// [toString] is a plain sentence rather than the exception class name because
/// the debug logs print it verbatim; the user-facing wording is localised in
/// `common/error_presentation.dart`.
class NetworkUnavailableException implements Exception {
  const NetworkUnavailableException(this.kind);

  final NetworkFailureKind kind;

  /// No network path — tell the user to connect rather than making them wait.
  static const NetworkUnavailableException offline =
      NetworkUnavailableException(NetworkFailureKind.offline);

  /// Connected, but the server did not answer in time.
  static const NetworkUnavailableException timedOut =
      NetworkUnavailableException(NetworkFailureKind.timedOut);

  @override
  String toString() => switch (kind) {
        NetworkFailureKind.offline => 'No internet connection',
        NetworkFailureKind.timedOut => 'Request timed out',
      };
}

/// Answers one question: does this device have a network path *right now*?
///
/// Every remote call checks this first. Without it an offline device sits on
/// the full `http_timeout_sec` connect timeout — twice over, once for the
/// handshake and again for the call that needed it — before showing an error
/// that says nothing about the actual problem. The check is a local platform
/// lookup, so it costs microseconds and turns that wait into an immediate
/// "connect to the internet".
///
/// **What it does not do:** the platform reports whether an interface is
/// attached, not whether the internet is reachable through it. A captive
/// portal or a Wi-Fi with no upstream still reads as online, and those calls
/// fall through to the timeout path — which is why
/// [NetworkFailureKind.timedOut] exists alongside [NetworkFailureKind.offline].
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  /// Swappable so tests can inject a fake without threading an instance
  /// through every service constructor.
  static ConnectivityService instance = ConnectivityService();

  final Connectivity _connectivity;

  /// The lookup is local and near-instant. If it has not answered by now the
  /// answer is not worth waiting for — guessing "online" costs one request,
  /// hanging here costs the whole screen.
  static const Duration _probeTimeout = Duration(seconds: 2);

  /// True when at least one network interface is attached.
  ///
  /// Fails **open**: if the platform channel is missing or throws (unit tests,
  /// an unsupported host), this reports online so the check can never be the
  /// reason a working device stops making requests.
  Future<bool> isOnline() async {
    try {
      final results =
          await _connectivity.checkConnectivity().timeout(_probeTimeout);
      // An empty list is the platform saying "no interfaces", so `any` on it
      // correctly reports offline.
      return results.any((result) => result != ConnectivityResult.none);
    } catch (e) {
      debugPrint('[Connectivity] check unavailable ($e) — assuming online.');
      return true;
    }
  }

  /// Throws [NetworkUnavailableException.offline] when there is no network
  /// path. [what] names the call being guarded, for the log line only.
  Future<void> ensureOnline(String what) async {
    if (await isOnline()) return;
    debugPrint('[Connectivity] ✖ $what not sent — device is offline.');
    throw NetworkUnavailableException.offline;
  }

  /// Emits true/false as interfaces come and go. Lets a screen recover on its
  /// own the moment Wi-Fi comes back, rather than waiting for a manual retry.
  Stream<bool> get onStatusChange => _connectivity.onConnectivityChanged.map(
        (results) => results.any((result) => result != ConnectivityResult.none),
      );
}
