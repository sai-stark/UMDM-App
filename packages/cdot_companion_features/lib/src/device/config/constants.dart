import 'package:flutter/foundation.dart';

/// Configuration constants for telemetry collection and tracking.
class AppConstants {
  AppConstants._();

  // ── Backend defaults ─────────────────────────────────────────────────────
  static const String defaultBackendUrl = 'http://192.168.75.37:8080/telemetry';
  static const String defaultAgentHandoffUrl =
      'http://192.168.75.37:8080/api/v1/agent/handoff';
  static const String defaultUserDetailsBackendUrl =
      'http://192.168.75.37:8080/api/v1/agent/user-details';
  static const int defaultPollingIntervalSec = 30;
  static const int minPollingIntervalSec = 10;
  static const int maxPollingIntervalSec = 300;
  static const int defaultHttpTimeoutSec = 15;
  static const int minHttpTimeoutSec = 5;
  static const int maxHttpTimeoutSec = 60;
  static const int defaultRetryCount = 3;
  static const int maxRetryCount = 5;
  static const bool defaultAutoRefreshEnabled = true;
  static const bool defaultCollectSerial = false;
  static const bool defaultEnableGeocoding = false;
  static const bool defaultDebugMode = kDebugMode;
  static const String defaultDummyString = '';

  // Exponential backoff delays (index = attempt number starting at 0)
  static const List<Duration> retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  // ── Location ─────────────────────────────────────────────────────────────
  static const int locationTimeoutSec = 10;
  static const int consecutiveFailureThreshold = 3;
}
