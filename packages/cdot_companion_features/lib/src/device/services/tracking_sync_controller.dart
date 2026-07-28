import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/geo_payload.dart';
import 'location_service.dart';
import 'location_spoof_detector.dart';
import 'payload_service.dart';

/// What one pass of the tracking loop actually achieved.
///
/// Reported out through [TrackingSyncController.onCycle] so the foreground
/// service can relabel its notification and the UI can show the real state of
/// telemetry rather than guessing from a timestamp.
enum TrackingCycleOutcome {
  /// Posted, with coordinates attached.
  sent,

  /// Posted, but with no coordinates — permission, spoofing or a failed fix.
  /// `locationStatus` in the payload carries the reason.
  sentWithoutLocation,

  /// The device is offline. Nothing left the device.
  offline,

  /// The post was attempted and rejected or abandoned.
  failed,
}

/// A serialisable summary of one loop pass, small enough to cross the isolate
/// boundary as a plain map.
@immutable
class TrackingCycleResult {
  const TrackingCycleResult({
    required this.outcome,
    required this.at,
    required this.locationStatus,
    this.latitude,
    this.longitude,
    this.accuracy,
  });

  final TrackingCycleOutcome outcome;
  final DateTime at;

  /// Wire name of the location status the payload carried.
  final String locationStatus;

  final double? latitude;
  final double? longitude;
  final double? accuracy;

  bool get hasFix => latitude != null && longitude != null;

  Map<String, dynamic> toMap() => {
        'outcome': outcome.name,
        'at': at.toIso8601String(),
        'locationStatus': locationStatus,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy,
      };

  /// Rebuilds a result from [toMap]. Returns null for anything malformed —
  /// this crosses an isolate boundary, and a half-decoded status line is worse
  /// than none.
  static TrackingCycleResult? fromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final at = DateTime.tryParse(map['at'] as String? ?? '');
    if (at == null) return null;
    final outcome = TrackingCycleOutcome.values
        .where((o) => o.name == map['outcome'])
        .firstOrNull;
    if (outcome == null) return null;
    double? asDouble(Object? v) => v is num ? v.toDouble() : null;
    return TrackingCycleResult(
      outcome: outcome,
      at: at,
      locationStatus: map['locationStatus'] as String? ?? 'unknown',
      latitude: asDouble(map['latitude']),
      longitude: asDouble(map['longitude']),
      accuracy: asDouble(map['accuracy']),
    );
  }
}

/// Runs the telemetry loop: take a fix, post it, wait, repeat.
///
/// Owned by the background foreground-service isolate, which is the *only*
/// place telemetry is posted from — see `background_tracking_service.dart`.
/// The UI does not run a second copy: `PayloadService` holds its session in
/// static fields, and statics are per-isolate, so two loops would mean two
/// handshakes, two sessions and two watchdogs that cannot see each other's
/// traffic.
class TrackingSyncController {
  TrackingSyncController(
    this._config, {
    bool autoStart = true,
    this.onCycle,
    this.inForegroundService = false,
  }) {
    if (autoStart && _config.autoRefreshEnabled) {
      start();
    }
  }

  AppConfig _config;
  AppConfig get config => _config;

  /// Called after every pass, whatever the outcome.
  final void Function(TrackingCycleResult result)? onCycle;

  /// True when the loop runs inside a location foreground service, which is
  /// already holding an ongoing notification of its own.
  final bool inForegroundService;

  Timer? _timer;
  Timer? _watchdogTimer;
  bool _isRunning = false;

  bool get isRunning => _isRunning;

  /// Guards against a second post starting while the previous one is still
  /// retrying. With `retry_count` back-offs a single [_syncNow] can outlive a
  /// short `polling_interval_sec`, and overlapping posts would both stack up
  /// requests and reorder telemetry.
  bool _syncInFlight = false;

  /// Replaced in [start] with one carrying the configured spoof watchlist.
  LocationService _locationService = LocationService();

  /// How long without a *successful* request before the session is treated as
  /// dead and re-established.
  ///
  /// This must always stay comfortably above the posting interval: the
  /// watchdog's job is to notice a loop that has stalled, not to expire a
  /// session that is simply waiting for its next scheduled slot. A flat 120s
  /// would kill every `polling_interval_sec` above 120 — the device would post
  /// exactly once and then sit expired.
  Duration get _idleTimeout {
    const floor = Duration(seconds: AppConstants.sessionIdleTimeoutSec);
    final headroom = _config.pollingInterval * 2 +
        const Duration(seconds: AppConstants.sessionIdleGraceSec);
    return headroom > floor ? headroom : floor;
  }

  Duration get _fixTimeout => Duration(
        seconds: inForegroundService
            ? AppConstants.backgroundLocationTimeoutSec
            : AppConstants.locationTimeoutSec,
      );

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _locationService =
        LocationService(extraSpoofPackages: _config.spoofAppPackages);

    debugPrint(
      '[TrackingSync] starting — posting every '
      '${_config.pollingIntervalSec}s, session idle timeout '
      '${_idleTimeout.inSeconds}s.',
    );

    _syncNow();
    // A fixed-cadence periodic timer keeps posts on the configured wall-clock
    // schedule; `_syncInFlight` drops a tick rather than letting posts overlap.
    _timer = Timer.periodic(_config.pollingInterval, (_) => _syncNow());

    _watchdogTimer = Timer.periodic(
      const Duration(seconds: AppConstants.sessionWatchdogTickSec),
      (_) => _checkIdle(),
    );
  }

  /// Adopts a newly pushed managed configuration.
  ///
  /// Restarts the loop only when something it actually schedules on changed —
  /// otherwise every unrelated restriction push (debug_mode, base_url) would
  /// reset the posting cadence and drop the pending tick.
  void applyConfig(AppConfig next) {
    final rescheduleNeeded =
        next.pollingIntervalSec != _config.pollingIntervalSec ||
            next.autoRefreshEnabled != _config.autoRefreshEnabled ||
            next.spoofAppPackages.join(',') != _config.spoofAppPackages.join(',');
    _config = next;
    if (!rescheduleNeeded) return;

    debugPrint(
      '[TrackingSync] managed config changed — cadence now '
      '${next.pollingIntervalSec}s, auto-refresh ${next.autoRefreshEnabled}.',
    );
    final wasRunning = _isRunning;
    stop();
    if (next.autoRefreshEnabled && wasRunning) start();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _isRunning = false;
  }

  void dispose() {
    stop();
  }

  /// Posts immediately, off-schedule. Used by the "sync now" control and by
  /// the service when it is asked to report on demand.
  Future<void> syncNow() => _syncNow();

  /// Drops a session that has gone quiet for longer than [_idleTimeout].
  ///
  /// It resets rather than stops: the next pass sees a null access token and
  /// re-runs the handoff by itself. Stopping the loop here — which is what a
  /// UI-owned controller could afford to do, because a human would eventually
  /// reopen the app — would leave a headless service permanently silent after
  /// one bad network patch.
  void _checkIdle() {
    final lastTime = PayloadService.lastRequestTime;
    if (lastTime == null) return;

    final elapsed = DateTime.now().difference(lastTime);
    if (elapsed < _idleTimeout) return;

    debugPrint(
      '[TrackingSync] no successful request for ${elapsed.inSeconds}s '
      '(timeout ${_idleTimeout.inSeconds}s) — re-establishing session.',
    );
    PayloadService.resetSession();
    PayloadService.onSessionExpired?.call();
  }

  Future<void> _syncNow() async {
    if (_syncInFlight) {
      debugPrint(
        '[TrackingSync] previous post still in flight — skipping this tick.',
      );
      return;
    }
    _syncInFlight = true;
    try {
      // A denied permission is not a reason to stop reporting: we still post
      // on schedule, and `locationStatus` in the payload explains the missing
      // coordinates.
      var status = await _locationService.checkStatus();

      GeoData? geo;
      SpoofReport? spoofReport;
      if (status == LocationPermissionStatus.granted) {
        try {
          final fix = await _locationService.getCurrentPosition(
            timeout: _fixTimeout,
            enableGeocoding: _config.enableGeocoding,
            inForegroundService: inForegroundService,
          );
          spoofReport = fix.spoofReport;

          // A fix the detector doesn't believe is never posted as a location.
          // The post itself still goes out — dropping it would look identical
          // to a device that is simply offline, and the backend would lose the
          // one thing it most needs to know.
          if (spoofReport?.blocked(strict: _config.strictSpoofBlocking) ?? false) {
            status = LocationPermissionStatus.spoofDetected;
            debugPrint(
              '[TrackingSync] fix REJECTED as spoofed ($spoofReport) — '
              'posting without geo_data.',
            );
          } else {
            geo = fix;
          }
        } catch (e) {
          debugPrint('[TrackingSync] location fix failed ($e) — posting without geo_data.');
        }
      } else {
        debugPrint('[TrackingSync] location ${status.wireName} — posting without geo_data.');
      }

      final payloadService = PayloadService(_config);
      final payload = payloadService.buildPayload(
        geo: geo,
        locationStatus: status,
        spoofReport: spoofReport,
      );

      final result = await payloadService.post(payload);

      // A 401 leaves the stored token in place, so without this the loop would
      // keep replaying a token the server has already refused. Clearing it
      // makes the next pass re-run the handoff.
      if (result == PostResult.unauthorized) {
        PayloadService.resetSession();
      }

      _report(result, status, geo);
    } catch (e) {
      debugPrint('[TrackingSync] telemetry sync failed: $e');
      _report(PostResult.retryExhausted, LocationPermissionStatus.notDetermined, null);
    } finally {
      _syncInFlight = false;
    }
  }

  void _report(
    PostResult result,
    LocationPermissionStatus status,
    GeoData? geo,
  ) {
    final callback = onCycle;
    if (callback == null) return;

    final TrackingCycleOutcome outcome;
    switch (result) {
      case PostResult.success:
        outcome = geo != null
            ? TrackingCycleOutcome.sent
            : TrackingCycleOutcome.sentWithoutLocation;
      case PostResult.offline:
        outcome = TrackingCycleOutcome.offline;
      case PostResult.retryExhausted:
      case PostResult.configError:
      case PostResult.unauthorized:
        outcome = TrackingCycleOutcome.failed;
    }

    callback(
      TrackingCycleResult(
        outcome: outcome,
        at: DateTime.now(),
        locationStatus: status.wireName,
        latitude: geo?.latitude,
        longitude: geo?.longitude,
        accuracy: geo?.accuracy,
      ),
    );
  }
}
