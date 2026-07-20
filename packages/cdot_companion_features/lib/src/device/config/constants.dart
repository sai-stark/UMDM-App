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
  // ── UEM console API (profile + detailed device summary) ──────────────────
  /// Base URL of the UEM backend REST API. Endpoint paths are appended to this
  /// (e.g. `/android/profiles/{id}`, `/android/detailed-device-summary`).
  static const String defaultUembBaseUrl = 'http://192.168.75.37:8090/uemb';

  /// Backend UUID of the management profile applied to this device. Injected by
  /// the DPC via managed config (`profile_id`); the sample value here lets the
  /// screen resolve before that key is provisioned.
  static const String defaultProfileId = '471edf02-dd53-4616-8df9-a77eceba41ed';

  /// Backend UUID of this device in the UEM console. Injected by the DPC via
  /// managed config (`device_id`); the sample value is a stand-in until then.
  static const String defaultDeviceId = 'c94d22c5-3da0-4c9e-9a2c-42380d913892';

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
