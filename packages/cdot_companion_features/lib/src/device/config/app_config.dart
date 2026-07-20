import 'constants.dart';

/// Runtime configuration, optionally sourced from MDM managed app config.
/// When MDM config is unavailable, all fields fall back to [AppConstants] defaults.
class AppConfig {
  /// Endpoint the periodic telemetry payloads are POSTed to.
  final String backendUrl;

  /// Endpoint for the Phase 5 hardened agent handoff (DPoP token binding).
  final String agentHandoffUrl;

  /// Endpoint that returns the enrolled user's details (queried post Phase 4).
  final String userDetailsBackendUrl;

  /// Base URL of the UEM console REST API (profile + detailed device summary).
  final String uembBaseUrl;

  /// Backend UUID of the management profile applied to this device.
  final String profileId;

  /// Backend UUID of this device in the UEM console.
  final String deviceId;

  final int pollingIntervalSec;
  final bool autoRefreshEnabled;
  final int httpTimeoutSec;
  final int retryCount;
  final bool collectSerial;
  final bool enableGeocoding;
  final bool debugMode;
  final String dummyString;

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
    required this.backendUrl,
    required this.agentHandoffUrl,
    required this.userDetailsBackendUrl,
    required this.uembBaseUrl,
    required this.profileId,
    required this.deviceId,
    required this.pollingIntervalSec,
    required this.autoRefreshEnabled,
    required this.httpTimeoutSec,
    required this.retryCount,
    required this.collectSerial,
    required this.enableGeocoding,
    required this.debugMode,
    required this.dummyString,
    this.userEmail,
    this.authToken,
    this.userId,
    this.enrollmentSource = 'manual',
    this.isUsingDefaults = false,
  });

  factory AppConfig.defaults() => const AppConfig(
        backendUrl: AppConstants.defaultBackendUrl,
        agentHandoffUrl: AppConstants.defaultAgentHandoffUrl,
        userDetailsBackendUrl: AppConstants.defaultUserDetailsBackendUrl,
        uembBaseUrl: AppConstants.defaultUembBaseUrl,
        profileId: AppConstants.defaultProfileId,
        deviceId: AppConstants.defaultDeviceId,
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

    int clampedTimeout = (map['http_timeout_sec'] as int? ??
            AppConstants.defaultHttpTimeoutSec)
        .clamp(AppConstants.minHttpTimeoutSec, AppConstants.maxHttpTimeoutSec);

    int clampedRetry =
        (map['retry_count'] as int? ?? AppConstants.defaultRetryCount)
            .clamp(0, AppConstants.maxRetryCount);

    return AppConfig(
      backendUrl:
          map['backend_url'] as String? ?? AppConstants.defaultBackendUrl,
      agentHandoffUrl: map['agent_handoff_url'] as String? ??
          AppConstants.defaultAgentHandoffUrl,
      userDetailsBackendUrl: map['user_details_url'] as String? ??
          AppConstants.defaultUserDetailsBackendUrl,
      uembBaseUrl:
          map['uemb_base_url'] as String? ?? AppConstants.defaultUembBaseUrl,
      profileId: map['profile_id'] as String? ?? AppConstants.defaultProfileId,
      deviceId: map['device_id'] as String? ?? AppConstants.defaultDeviceId,
      pollingIntervalSec: clampedInterval,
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
      // ── Silent enrollment identity ──────────────────────────────────
      userEmail: _nonEmpty(map['user_email'] as String?),
      authToken: _nonEmpty(map['auth_token'] as String?),
      userId: _nonEmpty(map['user_id'] as String?),
      enrollmentSource: map['enrollment_source'] as String? ?? 'manual',
      isUsingDefaults: false,
    );
  }

  /// Returns null for empty/whitespace-only strings so callers can use ?? cleanly.
  static String? _nonEmpty(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v.trim();

  Duration get httpTimeout => Duration(seconds: httpTimeoutSec);
  Duration get pollingInterval => Duration(seconds: pollingIntervalSec);

  /// Ordered key/value view used by the Debug Config screen.
  List<MapEntry<String, String>> toDebugEntries() => [
        MapEntry('telemetry_backend_url', backendUrl),
        MapEntry('agent_handoff_url', agentHandoffUrl),
        MapEntry('user_details_url', userDetailsBackendUrl),
        MapEntry('uemb_base_url', uembBaseUrl),
        MapEntry('profile_id', profileId),
        MapEntry('device_id', deviceId),
        MapEntry('polling_interval_sec', pollingIntervalSec.toString()),
        MapEntry('auto_refresh_enabled', autoRefreshEnabled.toString()),
        MapEntry('http_timeout_sec', httpTimeoutSec.toString()),
        MapEntry('retry_count', retryCount.toString()),
        MapEntry('collect_serial', collectSerial.toString()),
        MapEntry('enable_geocoding', enableGeocoding.toString()),
        MapEntry('debug_mode', debugMode.toString()),
        MapEntry('dummy_string', dummyString),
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
