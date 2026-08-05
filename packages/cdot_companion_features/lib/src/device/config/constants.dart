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

  /// Trades a refresh token for a new access token, without the attestation
  /// round trip the full handoff needs.
  ///
  /// Empty by default because this deployment has not shipped the endpoint yet
  /// (`POST /auth/refresh`, still pending in the backend requirements). Until
  /// an admin pushes `agent_refresh_path`, an expired session is re-established
  /// with a full handoff instead — the same thing that happens when a refresh
  /// is itself refused.
  static const String agentRefreshPath = '';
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

  /// A single device record: `/{platform}/devices/{deviceId}`.
  ///
  /// `DELETE` on this path unenrolls the device — the console drops the record
  /// and stops managing it. Destructive and not undoable from the app.
  static const String devicePath = '/{platform}/devices/{deviceId}';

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

  // ── Time sync ────────────────────────────────────────────────────────────
  /// NTP hosts queried, in order, before anything else is tried. Overridable
  /// via managed config (`ntp_server`, comma-separated); set it to an empty
  /// string on a network that blocks outbound UDP/123 to skip straight to the
  /// time endpoint below.
  static const List<String> defaultNtpServers = ['ntp.cdotb.ernet.in'];

  /// Budget for one SNTP exchange, DNS included (`ntp_timeout_sec`).
  static const int defaultNtpTimeoutSec = 5;
  static const int minNtpTimeoutSec = 1;
  static const int maxNtpTimeoutSec = 30;

  /// The backend's time endpoint, used when no NTP server answers:
  /// `GET {base}/api/admin/keycloak/time` → `{"serverTimeEpochMillis": …}`.
  /// It is Keycloak's own clock — the one that judges every DPoP `iat` — so it
  /// is the right second opinion. Overridable via managed config
  /// (`time_api_path`); empty skips it and leaves the device clock.
  static const String keycloakTimePath = '/api/admin/keycloak/tim';

  /// The signed-in employee's record, on the same Keycloak admin service as the
  /// time endpoint above: `GET {base}/api/admin/users/{userId}` →
  /// `UserRepresentation`. The id is substituted for `{userId}` and comes from
  /// the device summary, not from a login: this app never authenticates a
  /// person, it authenticates a device, and the console is what knows who that
  /// device belongs to. Overridable via managed config (`user_api_path`);
  /// empty means the deployment does not expose it and the account details
  /// are simply not shown.
  static const String keycloakUserPath = '/api/admin/users/{userId}';

  /// How long a resolved time sample is reused before the chain runs again.
  static const int timeSyncMaxAgeSec = 900;

  // Note: there are deliberately no default profile/device ids. The device id
  // comes from the agent handoff and the profile id from the device summary it
  // resolves; managed config (`device_id` / `profile_id`) may override either.
  // When neither is available the screens surface an error rather than showing
  // another device's data.

  /// How often the background tracking service takes a fix and posts
  /// telemetry. Five minutes is the shipping default: the service runs for as
  /// long as the device is on, so a tighter loop costs battery all day rather
  /// than only while a screen is open. Overridable via managed config
  /// (`polling_interval_sec`) anywhere in the range below.
  static const int defaultPollingIntervalSec = 300;
  static const int minPollingIntervalSec = 10;
  static const int maxPollingIntervalSec = 3600;

  // ── Background tracking service ──────────────────────────────────────────
  /// Notification channel and id for the location foreground service. Android
  /// requires a visible, ongoing notification for the whole time the service
  /// runs; these identify it.
  static const String trackingNotificationChannelId = 'cdot_umdm_tracking';
  static const int trackingNotificationId = 20260728;

  /// Grace period before the service gives up on a location fix and posts
  /// without one. Deliberately longer than [locationTimeoutSec]: a cold GPS
  /// start after boot is slower than a warm fix on an open screen.
  static const int backgroundLocationTimeoutSec = 45;

  /// Baseline for how long the tracking loop tolerates going without a
  /// *successful* request before it expires the session.
  ///
  /// This is a floor, not the whole rule: the effective timeout is
  /// `max(sessionIdleTimeoutSec, 2 × polling_interval_sec + grace)`, because a
  /// device configured to post every 300s is idle by design between posts and
  /// must not be logged out for it. See `TrackingSyncController._idleTimeout`.
  static const int sessionIdleTimeoutSec = 120;

  /// Slack added on top of two posting intervals before the idle watchdog
  /// fires, so one dropped or slow post doesn't end the session.
  static const int sessionIdleGraceSec = 30;

  /// How often the idle watchdog checks. Expiry granularity doesn't need to be
  /// finer than this, and a 1s tick woke the CPU needlessly.
  static const int sessionWatchdogTickSec = 5;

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

  /// When true, a fix is refused as soon as spoofing *capability* is found on
  /// the device (confidence `medium`), not only when spoofing is observed in
  /// use (`high`). Off by default: a device with a fake-GPS app installed but
  /// unused would otherwise never report a location again. Overridable via
  /// managed config (`strict_spoof_blocking`).
  static const bool defaultStrictSpoofBlocking = false;
  static const int consecutiveFailureThreshold = 3;
}
