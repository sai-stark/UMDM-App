import 'dart:io' show Platform;

import 'constants.dart';

/// Runtime configuration, optionally sourced from MDM managed app config.
/// When MDM config is unavailable, all fields fall back to [AppConstants] defaults.
class AppConfig {
  /// The one host every call goes to. Endpoint paths from [AppConstants] are
  /// appended to it — see [endpoint].
  final String baseUrl;

  /// Backend UUID of the management profile applied to this device, when the
  /// DPC pushes one. Normally null — the id is read off the device summary.
  final String? profileId;

  /// Backend UUID of this device in the UEM console, when the DPC pushes one.
  /// Normally null — the id is returned by the agent handoff.
  final String? deviceId;

  final int pollingIntervalSec;

  /// How long cached console data stays fresh before a screen re-fetches it,
  /// in seconds. See [AppConstants.defaultSyncIntervalSec].
  final int syncIntervalSec;

  final bool autoRefreshEnabled;
  final int httpTimeoutSec;
  final int retryCount;
  final bool collectSerial;
  final bool enableGeocoding;
  final bool debugMode;
  final String dummyString;

  // ── GPS spoof detection ───────────────────────────────────────────────
  /// Refuse fixes on spoofing *capability*, not just observed spoofing.
  /// See [AppConstants.defaultStrictSpoofBlocking].
  final bool strictSpoofBlocking;

  /// Extra known-spoofer package names pushed by the EMM, on top of the
  /// detector's built-in watchlist. Lets a newly seen spoofing app be caught
  /// without shipping an app update.
  final List<String> spoofAppPackages;

  // ── Agent endpoints ───────────────────────────────────────────────────
  /// Paths appended to [baseUrl], `{platform}` placeholder included.
  final String agentHandoffPath;
  final String agentTelemetryPath;

  /// Path of the token-refresh endpoint. Empty means the deployment has none,
  /// and an expired session is re-established with a full handoff instead.
  final String agentRefreshPath;

  // ── DPoP proof claims ─────────────────────────────────────────────────
  /// Pinned `htm`/`htu` claims. Null means "derive from the actual request".
  final String? dpopHtm;
  final String? dpopHtu;

  /// Whole-second adjustments to the DPoP `iat` claim; the net offset applied
  /// is `incrementIat - decrementIat`.
  final int incrementIat;
  final int decrementIat;

  // ── Time sync ─────────────────────────────────────────────────────────
  /// NTP hosts to query, in order, as the primary time source. Empty means
  /// "don't try NTP" — for networks that block outbound UDP/123.
  final List<String> ntpServers;

  /// Budget for one SNTP exchange, DNS included.
  final int ntpTimeoutSec;

  /// Path of the backend time endpoint, appended to [baseUrl]. Used when no
  /// NTP server answers. Empty means "don't try it".
  final String timeApiPath;

  /// Absolute URL of the time endpoint, when the EMM pins one. Overrides
  /// [timeApiPath] entirely, so the endpoint can live on a host or base path
  /// other than [baseUrl] — Keycloak is behind `/haami`, not `/uemb`, if the
  /// deployment ever serves its clock from there directly. Null when unset.
  final String? timeApiUrlOverride;

  /// Timeout for the time endpoint specifically. Null falls back to
  /// [httpTimeoutSec] — a clock probe is not worth a separate knob until an
  /// operator needs one, and then it is here.
  final int? timeApiTimeoutSec;

  // ── Account ───────────────────────────────────────────────────────────
  /// Path of the Keycloak user endpoint, appended to [baseUrl], with
  /// `{userId}` substituted at request time. Empty means the deployment does
  /// not expose it, and the account details are omitted rather than guessed at.
  final String userApiPath;

  // ── Silent enrollment identity ────────────────────────────────────────
  // Populated by the DPC at enrollment time via app_restrictions.xml.
  // When non-empty the app skips the login screen entirely.

  /// Corporate email of the enrolled user (e.g. john@company.com).
  final String? userEmail;

  /// Short-lived session token issued by the UEM backend at enrollment.
  final String? authToken;

  /// Login/user ID of the enrolled user.
  final String? userId;

  /// How this device was enrolled: "managed_config" (silent) or "manual".
  final String enrollmentSource;

  /// True when no managed config was found and defaults are active.
  final bool isUsingDefaults;

  /// True when the device was enrolled via managed config (silent enrollment).
  /// When true the login screen must be bypassed.
  bool get isEnrolledViaProfile =>
      enrollmentSource == 'managed_config' &&
      (userEmail?.isNotEmpty ?? false) &&
      (authToken?.isNotEmpty ?? false);

  const AppConfig({
    required this.baseUrl,
    this.profileId,
    this.deviceId,
    required this.pollingIntervalSec,
    this.syncIntervalSec = AppConstants.defaultSyncIntervalSec,
    required this.autoRefreshEnabled,
    required this.httpTimeoutSec,
    required this.retryCount,
    required this.collectSerial,
    required this.enableGeocoding,
    required this.debugMode,
    required this.dummyString,
    this.strictSpoofBlocking = AppConstants.defaultStrictSpoofBlocking,
    this.spoofAppPackages = const [],
    this.agentHandoffPath = AppConstants.agentHandoffPath,
    this.agentTelemetryPath = AppConstants.agentTelemetryPath,
    this.agentRefreshPath = AppConstants.agentRefreshPath,
    this.dpopHtm = AppConstants.defaultDpopHtm,
    this.dpopHtu = AppConstants.defaultDpopHtu,
    this.incrementIat = AppConstants.defaultIncrementIat,
    this.decrementIat = AppConstants.defaultDecrementIat,
    this.ntpServers = AppConstants.defaultNtpServers,
    this.ntpTimeoutSec = AppConstants.defaultNtpTimeoutSec,
    this.timeApiPath = AppConstants.keycloakTimePath,
    // TODO: revert to `this.timeApiUrlOverride,` after testing.
    this.timeApiUrlOverride = 'http://172.29.3.56:8080/uemb/api/admin/keycloak/tim',
    this.timeApiTimeoutSec,
    this.userApiPath = AppConstants.keycloakUserPath,
    this.userEmail,
    this.authToken,
    this.userId,
    this.enrollmentSource = 'manual',
    this.isUsingDefaults = false,
  });

  factory AppConfig.defaults() => const AppConfig(
        baseUrl: AppConstants.defaultBaseUrl,
        pollingIntervalSec: AppConstants.defaultPollingIntervalSec,
        autoRefreshEnabled: AppConstants.defaultAutoRefreshEnabled,
        httpTimeoutSec: AppConstants.defaultHttpTimeoutSec,
        retryCount: AppConstants.defaultRetryCount,
        collectSerial: AppConstants.defaultCollectSerial,
        enableGeocoding: AppConstants.defaultEnableGeocoding,
        debugMode: AppConstants.defaultDebugMode,
        dummyString: AppConstants.defaultDummyString,
        userEmail: null,
        authToken: null,
        userId: null,
        enrollmentSource: 'manual',
        isUsingDefaults: true,
      );

  /// Construct from a raw key→value map returned by the MDM channel.
  factory AppConfig.fromMdmMap(Map<String, dynamic> map) {
    int clampedInterval = (map['polling_interval_sec'] as int? ??
            AppConstants.defaultPollingIntervalSec)
        .clamp(
      AppConstants.minPollingIntervalSec,
      AppConstants.maxPollingIntervalSec,
    );

    int clampedSyncInterval = (map['sync_interval_sec'] as int? ??
            AppConstants.defaultSyncIntervalSec)
        .clamp(
      AppConstants.minSyncIntervalSec,
      AppConstants.maxSyncIntervalSec,
    );

    int clampedTimeout = (map['http_timeout_sec'] as int? ??
            AppConstants.defaultHttpTimeoutSec)
        .clamp(AppConstants.minHttpTimeoutSec, AppConstants.maxHttpTimeoutSec);

    int clampedRetry =
        (map['retry_count'] as int? ?? AppConstants.defaultRetryCount)
            .clamp(0, AppConstants.maxRetryCount);

    // Absent key → the pinned default; present-but-empty → null, meaning the
    // proof carries the real request method/URI instead.
    String? pinned(String key, String fallback) => map.containsKey(key)
        ? _nonEmpty(map[key] as String?)
        : fallback;

    int iatOffset(String key, int fallback) => (map[key] as int? ?? fallback)
        .clamp(0, AppConstants.maxIatOffsetSec);

    return AppConfig(
      baseUrl: _stripTrailingSlash(
        _nonEmpty(map['base_url'] as String?) ?? AppConstants.defaultBaseUrl,
      ),
      profileId: _nonEmpty(map['profile_id'] as String?),
      deviceId: _nonEmpty(map['device_id'] as String?),
      pollingIntervalSec: clampedInterval,
      syncIntervalSec: clampedSyncInterval,
      autoRefreshEnabled: map['auto_refresh_enabled'] as bool? ??
          AppConstants.defaultAutoRefreshEnabled,
      httpTimeoutSec: clampedTimeout,
      retryCount: clampedRetry,
      collectSerial:
          map['collect_serial'] as bool? ?? AppConstants.defaultCollectSerial,
      enableGeocoding: map['enable_geocoding'] as bool? ??
          AppConstants.defaultEnableGeocoding,
      debugMode: map['debug_mode'] as bool? ?? AppConstants.defaultDebugMode,
      dummyString:
          map['dummy_string'] as String? ?? AppConstants.defaultDummyString,
      // ── GPS spoof detection ─────────────────────────────────────────
      strictSpoofBlocking: map['strict_spoof_blocking'] as bool? ??
          AppConstants.defaultStrictSpoofBlocking,
      spoofAppPackages: _stringList(map['spoof_app_packages']),
      // ── Agent endpoints & DPoP proof claims ─────────────────────────
      agentHandoffPath: _nonEmpty(map['agent_handoff_path'] as String?) ??
          AppConstants.agentHandoffPath,
      agentTelemetryPath: _nonEmpty(map['agent_telemetry_path'] as String?) ??
          AppConstants.agentTelemetryPath,
      agentRefreshPath: _nonEmpty(map['agent_refresh_path'] as String?) ??
          AppConstants.agentRefreshPath,
      dpopHtm: pinned('dpop_htm', AppConstants.defaultDpopHtm),
      dpopHtu: pinned('dpop_htu', AppConstants.defaultDpopHtu),
      incrementIat:
          iatOffset('increment_iat', AppConstants.defaultIncrementIat),
      decrementIat:
          iatOffset('decrement_iat', AppConstants.defaultDecrementIat),
      // ── Time sync ───────────────────────────────────────────────────
      // Absent key → the built-in host; present-but-empty → no NTP at all,
      // which is how an admin opts a UDP-blocked network out of the probe.
      ntpServers: map.containsKey('ntp_server')
          ? _stringList(map['ntp_server'])
          : AppConstants.defaultNtpServers,
      ntpTimeoutSec: (map['ntp_timeout_sec'] as int? ??
              AppConstants.defaultNtpTimeoutSec)
          .clamp(AppConstants.minNtpTimeoutSec, AppConstants.maxNtpTimeoutSec),
      timeApiPath: map.containsKey('time_api_path')
          ? (_nonEmpty(map['time_api_path'] as String?) ?? '')
          : AppConstants.keycloakTimePath,
      // A malformed override is ignored rather than obeyed: the fallback path
      // still works, and a typo that quietly disabled clock sync would only
      // show up as DPoP proofs being refused weeks later.
      timeApiUrlOverride: _absoluteUrl(map['time_api_url'] as String?),
      timeApiTimeoutSec: _optionalSeconds(
        map['time_api_timeout_sec'],
        min: AppConstants.minHttpTimeoutSec,
        max: AppConstants.maxHttpTimeoutSec,
      ),
      // ── Account ─────────────────────────────────────────────────────
      userApiPath: map.containsKey('user_api_path')
          ? (_nonEmpty(map['user_api_path'] as String?) ?? '')
          : AppConstants.keycloakUserPath,
      // ── Silent enrollment identity ──────────────────────────────────
      userEmail: _nonEmpty(map['user_email'] as String?),
      authToken: _nonEmpty(map['auth_token'] as String?),
      userId: _nonEmpty(map['user_id'] as String?),
      enrollmentSource: map['enrollment_source'] as String? ?? 'manual',
      isUsingDefaults: false,
    );
  }

  /// A list pushed as either a `multi-select`/`string-array` restriction or a
  /// comma-separated string, whichever the EMM console emits.
  static List<String> _stringList(Object? raw) {
    final Iterable<String> parts;
    if (raw is List) {
      parts = raw.map((e) => e.toString());
    } else if (raw is String) {
      parts = raw.split(',');
    } else {
      return const [];
    }
    return parts
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
  }

  /// Returns null for empty/whitespace-only strings so callers can use ?? cleanly.
  static String? _nonEmpty(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v.trim();

  /// An absolute `http`/`https` URL, or null when the value is absent, empty
  /// or not one. Anything else would be pushed straight into a request that
  /// could only fail.
  static String? _absoluteUrl(String? raw) {
    final value = _nonEmpty(raw);
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    // `Uri.parse('https://')` reports an authority, but an empty host — which
    // would sail through a hasAuthority check and then fail every request.
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return _stripTrailingSlash(value);
  }

  /// An optional seconds value, clamped when present. Null means "fall back to
  /// the general setting".
  ///
  /// An EMM console cannot leave an integer restriction blank — it pushes the
  /// declared default — so zero or less is how "not set" arrives on the wire,
  /// and is read as such rather than clamped up to [min].
  static int? _optionalSeconds(Object? raw, {required int min, required int max}) {
    final value = raw is int ? raw : (raw is num ? raw.toInt() : null);
    if (value == null || value <= 0) return null;
    return value.clamp(min, max);
  }

  /// Endpoint paths carry their own leading slash, so the base must not end
  /// in one.
  static String _stripTrailingSlash(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  Duration get httpTimeout => Duration(seconds: httpTimeoutSec);
  Duration get pollingInterval => Duration(seconds: pollingIntervalSec);

  /// Freshness window for cached console data — data younger than this is
  /// served from storage without an API call.
  Duration get syncInterval => Duration(seconds: syncIntervalSec);

  // ── Endpoint resolution ────────────────────────────────────────────────
  /// The `{platform}` path segment every endpoint is prefixed with.
  static String get platformSegment => Platform.isIOS ? 'ios' : 'android';

  /// Substitutes `{platform}` in a path. Paths without the placeholder pass
  /// through untouched.
  static String withPlatform(String path) =>
      path.replaceAll('{platform}', platformSegment);

  /// Platform-resolved path for [path], relative to [baseUrl].
  String path(String path) => withPlatform(path);

  /// Absolute URL for the endpoint at [path].
  String endpoint(String path) => '$baseUrl${withPlatform(path)}';

  /// `POST {base}/{platform}/device/agent/handoff`
  String get agentHandoffUrl => endpoint(agentHandoffPath);

  /// `POST {base}/{platform}/device/agent/telemetry`
  String get agentTelemetryUrl => endpoint(agentTelemetryPath);

  /// Where to trade a refresh token for a new access token, or null when the
  /// deployment has no such endpoint — see [agentRefreshPath].
  String? get agentRefreshUrl =>
      agentRefreshPath.isEmpty ? null : endpoint(agentRefreshPath);

  /// The time endpoint to call — the clock DPoP proofs are judged against.
  ///
  /// Resolved in this order:
  ///   1. [timeApiUrlOverride] (`time_api_url`), used verbatim,
  ///   2. `{baseUrl}{timeApiPath}` (`time_api_path`),
  ///   3. null — both were cleared, so the chain stops after NTP.
  String? get timeApiUrl {
    final override = timeApiUrlOverride;
    if (override != null) return override;
    return timeApiPath.isEmpty ? null : endpoint(timeApiPath);
  }

  /// Budget for one SNTP exchange.
  Duration get ntpTimeout => Duration(seconds: ntpTimeoutSec);

  /// Budget for one call to the time endpoint.
  Duration get timeApiTimeout =>
      Duration(seconds: timeApiTimeoutSec ?? httpTimeoutSec);

  /// Ordered key/value view used by the Debug Config screen.
  List<MapEntry<String, String>> toDebugEntries() => [
        MapEntry('base_url', baseUrl),
        MapEntry('agent_handoff_url', agentHandoffUrl),
        MapEntry('agent_telemetry_url', agentTelemetryUrl),
        MapEntry(
          'detailed_device_summary_url',
          endpoint(AppConstants.deviceSummaryPath),
        ),
        MapEntry(
          'effective_profile_url',
          endpoint(AppConstants.effectiveProfilePath)
              .replaceAll('{deviceId}', deviceId ?? '{deviceId}'),
        ),
        MapEntry('profile_id', profileId ?? '(not set)'),
        MapEntry('device_id', deviceId ?? '(not set)'),
        MapEntry('polling_interval_sec', pollingIntervalSec.toString()),
        MapEntry('sync_interval_sec', syncIntervalSec.toString()),
        MapEntry('auto_refresh_enabled', autoRefreshEnabled.toString()),
        MapEntry('http_timeout_sec', httpTimeoutSec.toString()),
        MapEntry('retry_count', retryCount.toString()),
        MapEntry('collect_serial', collectSerial.toString()),
        MapEntry('enable_geocoding', enableGeocoding.toString()),
        MapEntry('debug_mode', debugMode.toString()),
        MapEntry('dummy_string', dummyString),
        MapEntry('strict_spoof_blocking', strictSpoofBlocking.toString()),
        MapEntry(
          'spoof_app_packages',
          spoofAppPackages.isEmpty ? '(built-in list only)' : spoofAppPackages.join(', '),
        ),
        MapEntry('agent_handoff_path', agentHandoffPath),
        MapEntry('agent_telemetry_path', agentTelemetryPath),
        MapEntry(
          'agent_refresh_path',
          agentRefreshPath.isEmpty ? '(not set — full handoff instead)' : agentRefreshPath,
        ),
        MapEntry('dpop_htm', dpopHtm ?? '(from request)'),
        MapEntry('dpop_htu', dpopHtu ?? '(from request)'),
        MapEntry('increment_iat', incrementIat.toString()),
        MapEntry('decrement_iat', decrementIat.toString()),
        MapEntry(
          'ntp_server',
          ntpServers.isEmpty ? '(NTP disabled)' : ntpServers.join(', '),
        ),
        MapEntry('ntp_timeout_sec', ntpTimeoutSec.toString()),
        MapEntry('time_api_path', timeApiPath.isEmpty ? '(cleared)' : timeApiPath),
        MapEntry(
          'time_api_url (override)',
          timeApiUrlOverride ?? '(not set — derived from base_url)',
        ),
        MapEntry(
          'time_api_url (effective)',
          timeApiUrl ?? '(time endpoint disabled)',
        ),
        MapEntry(
          'time_api_timeout_sec',
          timeApiTimeoutSec?.toString() ??
              '${timeApiTimeout.inSeconds} (from http_timeout_sec)',
        ),
        MapEntry(
          'user_api_path',
          userApiPath.isEmpty ? '(cleared)' : userApiPath,
        ),
        MapEntry('source', isUsingDefaults ? 'defaults' : 'MDM managed config'),
        MapEntry('enrollment_source', enrollmentSource),
        MapEntry('user_email', userEmail ?? '(not set)'),
        MapEntry('user_id', userId ?? '(not set)'),
        MapEntry(
          'auth_token',
          authToken != null ? '****** (present)' : '(not set)',
        ),
        MapEntry('enrolled_via_profile', isEnrolledViaProfile.toString()),
      ];
}
