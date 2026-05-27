import 'constants.dart';

/// Runtime configuration, optionally sourced from MDM managed app config.
/// When MDM config is unavailable, all fields fall back to [AppConstants] defaults.
class AppConfig {
  final String backendUrl;
  final int pollingIntervalSec;
  final bool autoRefreshEnabled;
  final int httpTimeoutSec;
  final int retryCount;
  final bool collectSerial;
  final bool enableGeocoding;
  final bool debugMode;
  final String dummyString;

  /// True when no managed config was found and defaults are active.
  final bool isUsingDefaults;

  const AppConfig({
    required this.backendUrl,
    required this.pollingIntervalSec,
    required this.autoRefreshEnabled,
    required this.httpTimeoutSec,
    required this.retryCount,
    required this.collectSerial,
    required this.enableGeocoding,
    required this.debugMode,
    required this.dummyString,
    this.isUsingDefaults = false,
  });

  factory AppConfig.defaults() => const AppConfig(
        backendUrl: AppConstants.defaultBackendUrl,
        pollingIntervalSec: AppConstants.defaultPollingIntervalSec,
        autoRefreshEnabled: AppConstants.defaultAutoRefreshEnabled,
        httpTimeoutSec: AppConstants.defaultHttpTimeoutSec,
        retryCount: AppConstants.defaultRetryCount,
        collectSerial: AppConstants.defaultCollectSerial,
        enableGeocoding: AppConstants.defaultEnableGeocoding,
        debugMode: AppConstants.defaultDebugMode,
        dummyString: AppConstants.defaultDummyString,
        isUsingDefaults: true,
      );

  /// Construct from a raw key→value map returned by the MDM channel.
  factory AppConfig.fromMdmMap(Map<String, dynamic> map) {
    int clampedInterval = (map['polling_interval_sec'] as int? ??
            AppConstants.defaultPollingIntervalSec)
        .clamp(AppConstants.minPollingIntervalSec,
            AppConstants.maxPollingIntervalSec);

    int clampedTimeout =
        (map['http_timeout_sec'] as int? ?? AppConstants.defaultHttpTimeoutSec)
            .clamp(AppConstants.minHttpTimeoutSec, AppConstants.maxHttpTimeoutSec);

    int clampedRetry =
        (map['retry_count'] as int? ?? AppConstants.defaultRetryCount)
            .clamp(0, AppConstants.maxRetryCount);

    return AppConfig(
      backendUrl:
          map['backend_url'] as String? ?? AppConstants.defaultBackendUrl,
      pollingIntervalSec: clampedInterval,
      autoRefreshEnabled: map['auto_refresh_enabled'] as bool? ??
          AppConstants.defaultAutoRefreshEnabled,
      httpTimeoutSec: clampedTimeout,
      retryCount: clampedRetry,
      collectSerial:
          map['collect_serial'] as bool? ?? AppConstants.defaultCollectSerial,
      enableGeocoding:
          map['enable_geocoding'] as bool? ?? AppConstants.defaultEnableGeocoding,
      debugMode: map['debug_mode'] as bool? ?? AppConstants.defaultDebugMode,
      dummyString:
          map['dummy_string'] as String? ?? AppConstants.defaultDummyString,
      isUsingDefaults: false,
    );
  }

  Duration get httpTimeout => Duration(seconds: httpTimeoutSec);
  Duration get pollingInterval => Duration(seconds: pollingIntervalSec);

  /// Ordered key/value view used by the Debug Config screen.
  List<MapEntry<String, String>> toDebugEntries() => [
        MapEntry('backend_url', backendUrl),
        MapEntry('polling_interval_sec', pollingIntervalSec.toString()),
        MapEntry('auto_refresh_enabled', autoRefreshEnabled.toString()),
        MapEntry('http_timeout_sec', httpTimeoutSec.toString()),
        MapEntry('retry_count', retryCount.toString()),
        MapEntry('collect_serial', collectSerial.toString()),
        MapEntry('enable_geocoding', enableGeocoding.toString()),
        MapEntry('debug_mode', debugMode.toString()),
        MapEntry('dummy_string', dummyString),
        MapEntry('source', isUsingDefaults ? 'defaults' : 'MDM managed config'),
      ];
}
