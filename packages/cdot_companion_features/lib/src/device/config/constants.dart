import 'package:flutter/foundation.dart';

/// Configuration constants for telemetry collection and tracking.
class AppConstants {
  AppConstants._();

  // ── Backend ──────────────────────────────────────────────────────────────
  /// The one host every call goes to. Overridable via managed config
  /// (`base_url`); no trailing slash.
  static const String defaultBaseUrl = 'http://192.168.75.37:8090';

  /// Endpoint paths, appended to the base URL. `{platform}` is substituted at
  /// request time with `android` or `ios` — see `AppConfig.platformSegment`.
  static const String agentHandoffPath = '/{platform}/device/agent/handoff';
  static const String agentTelemetryPath = '/{platform}/device/agent/telemetry';
  static const String deviceSummaryPath =
      '/{platform}/detailed-device-summary';

  /// The device's profile id is appended: `/{platform}/profiles/{id}`.
  static const String profilesPath = '/{platform}/profiles';

  /// Keystore alias of the hardware-backed DPoP keypair. Every call except the
  /// handoff proves possession of this key, so the handoff and all subsequent
  /// requests must agree on the alias.
  static const String dpopKeyAlias = 'cdot_dpop_key_2026';

  // Note: there are deliberately no default profile/device ids. The device id
  // comes from the agent handoff and the profile id from the device summary it
  // resolves; managed config (`device_id` / `profile_id`) may override either.
  // When neither is available the screens surface an error rather than showing
  // another device's data.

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
