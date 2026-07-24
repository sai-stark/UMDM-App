import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/foundation.dart';

/// Configuration constants for telemetry collection and tracking.
class AppConstants {
  AppConstants._();

  // ── Backend ──────────────────────────────────────────────────────────────
  /// The one host every call goes to. Overridable via managed config
  /// (`base_url`); no trailing slash.
  static const String defaultBaseUrl = 'https://cmdm.cdot.in/uemb';

  /// Endpoint paths, appended to the base URL. `{platform}` is substituted at
  /// request time with `android` or `ios` — see `AppConfig.platformSegment`.
  /// The two agent paths are overridable via managed config
  /// (`agent_handoff_path` / `agent_telemetry_path`).
  static const String agentHandoffPath = '/{platform}/devices/agent/handoff';
  static const String agentTelemetryPath = '/{platform}/devices/agent/telemetry';
  static const String deviceSummaryPath =
      '/{platform}/detailed-device-summary';

  /// The effective (currently-applied) profile for a device. The device id is
  /// substituted for `{deviceId}`:
  /// `/{platform}/devices/{deviceId}/effective-profile`.
  static const String effectiveProfilePath =
      '/{platform}/devices/{deviceId}/effective-profile';

  /// The applications installed on a device (paged). The device id is
  /// substituted for `{deviceId}`, with `pageNumber` / `pageSize` query params:
  /// `/{platform}/devices/{deviceId}/applications`.
  static const String applicationsPath =
      '/{platform}/devices/{deviceId}/applications';

  /// Keystore alias of the hardware-backed DPoP keypair. Every call except the
  /// handoff proves possession of this key, so the handoff and all subsequent
  /// requests must agree on the alias.
  static const String dpopKeyAlias = 'cdot_dpop_key_2026';

  /// DPoP proof claims. `htm`/`htu` are pinned to the token endpoint because
  /// the server validates every proof against it regardless of the request
  /// being made; clearing either via managed config (`dpop_htm` / `dpop_htu`,
  /// set to an empty string) makes the proof carry the real request method /
  /// URI instead.
  static const String defaultDpopHtm = 'POST';
  static const String defaultDpopHtu = DpopProofBuilder.defaultHtu;

  /// Whole seconds added to / subtracted from the DPoP `iat` claim to absorb
  /// clock skew between device and server (`increment_iat` / `decrement_iat`).
  static const int defaultIncrementIat = 0;
  static const int defaultDecrementIat = 0;
  static const int maxIatOffsetSec = 300;

  // Note: there are deliberately no default profile/device ids. The device id
  // comes from the agent handoff and the profile id from the device summary it
  // resolves; managed config (`device_id` / `profile_id`) may override either.
  // When neither is available the screens surface an error rather than showing
  // another device's data.

  static const int defaultPollingIntervalSec = 30;
  static const int minPollingIntervalSec = 10;
  static const int maxPollingIntervalSec = 300;

  /// How long fetched console data (device summary, profile, applications) is
  /// cached before a screen re-hits the network, in seconds. While a cache
  /// entry is younger than this, the stored copy is served and no API call is
  /// made. Overridable via managed config (`sync_interval_sec`).
  static const int defaultSyncIntervalSec = 300;
  static const int minSyncIntervalSec = 5;
  static const int maxSyncIntervalSec = 86400;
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
