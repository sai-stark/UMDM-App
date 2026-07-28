import 'dart:async';

import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/geo_payload.dart';
import '../services/clock_sync_service.dart';
import '../services/data_cache_service.dart';
import '../services/location_service.dart';
import '../services/location_spoof_detector.dart';
import '../services/mdm_config_service.dart';
import '../services/payload_service.dart';

/// Emits each time Android broadcasts ACTION_APPLICATION_RESTRICTIONS_CHANGED,
/// i.e. the EMM pushed a new managed configuration. Drives the live refresh of
/// [mdmConfigProvider] so restriction changes apply without an app restart.
const _restrictionsChangedChannel =
    EventChannel('com.cdot.guard_device_track/restrictions_changed');

final restrictionsChangedProvider = StreamProvider<Object?>((ref) {
  return _restrictionsChangedChannel.receiveBroadcastStream();
});

/// MDM Managed App Configuration Provider
final mdmConfigProvider = FutureProvider<AppConfig>((ref) async {
  // Re-read whenever the platform reports a managed-config change, so newly
  // pushed restrictions (e.g. debug_mode) take effect live — no restart.
  ref.watch(restrictionsChangedProvider);
  final service = MdmConfigService();
  return service.load();
});

/// When the app last successfully fetched and stored any console data, loaded
/// from persistent storage and refreshed after each cache write. Watched by the
/// Settings screen to show "Last synced".
class LastSyncedNotifier extends StateNotifier<DateTime?> {
  LastSyncedNotifier() : super(null) {
    refresh();
  }

  /// Re-reads the stored last-synced timestamp into state.
  Future<void> refresh() async {
    state = await DataCacheService.instance.lastSynced();
  }
}

final lastSyncedProvider =
    StateNotifierProvider<LastSyncedNotifier, DateTime?>((ref) {
  return LastSyncedNotifier();
});

/// Refreshes [lastSyncedProvider] from storage after a data write. Deferred via
/// microtask because a provider must not mutate another provider mid-build.
void refreshLastSynced(Ref ref) {
  Future.microtask(() {
    ref.read(lastSyncedProvider.notifier).refresh();
  });
}

/// Verdict of the last GPS spoof check, wherever the fix was acquired.
///
/// The detector runs inside [LocationService], so the Location screen and the
/// background tracking loop both feed this without knowing about each other.
/// Home watches it to raise the briefing action — a spoofed location is
/// something the reader has to act on, not an instrument reading.
class SpoofReportNotifier extends StateNotifier<SpoofReport?> {
  SpoofReportNotifier() : super(LocationSpoofDetector.latest.value) {
    LocationSpoofDetector.latest.addListener(_sync);
  }

  void _sync() => state = LocationSpoofDetector.latest.value;

  @override
  void dispose() {
    LocationSpoofDetector.latest.removeListener(_sync);
    super.dispose();
  }
}

final spoofReportProvider =
    StateNotifierProvider<SpoofReportNotifier, SpoofReport?>((ref) {
  return SpoofReportNotifier();
});

/// Native provisioning state of this app instance — whether it runs inside a
/// DPC-managed work profile (`profileOwner`) or on a fully-managed device
/// (`deviceOwner`). Used to gate work-profile-only affordances such as the
/// unenroll button. Falls back to [WorkProfileStatus.none] off Android.
final workProfileStatusProvider = FutureProvider<WorkProfileStatus>((ref) async {
  return MdmConfigService().getProvisioningState();
});

/// Resolves the true time before anything signs a DPoP proof: NTP servers from
/// managed config first, then the backend's time endpoint, then the device
/// clock. The whole chain is printed under `[Clock]`.
///
/// Kept a provider of its own rather than folded into [agentHandshakeProvider]
/// so the resolved time is available — and visible in the log — even on a
/// device that never gets as far as a handshake.
final clockSyncProvider = FutureProvider<TimeSyncResult>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  return ClockSyncService.ensureSynced(config);
});

/// One-shot post-enrollment agent handshake (Phases 3–5). Watched once the
/// device is enrolled — it generates the hardware DPoP key, mints and publishes
/// the `agentId` Keyed App State event, assembles the integrity payload and
/// performs the hardened handoff, logging each phase under `[Handshake]`.
///
/// Idempotent: [PayloadService.performHandoff] reuses the existing keypair and
/// no-ops while a handshake is already in flight.
final agentHandshakeProvider = FutureProvider<bool>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  // The handoff's first proof is only accepted if its `iat` is close enough to
  // the server's clock, so the time chain has to have run before it is signed.
  await ref.watch(clockSyncProvider.future);
  return PayloadService(config).performHandoff();
});

/// Controls the active background tracking loop and posting telemetry payloads.
///
/// The loop only starts once **both** preconditions hold:
///
///  * the managed configuration has resolved — otherwise the controller would
///    be built from [AppConfig.defaults] and run at the default 30s cadence
///    instead of the `polling_interval_sec` the EMM pushed, and
///  * the agent handshake has completed — telemetry is DPoP-bound, so posting
///    before the handoff has no access token, earns a 401, and trips the
///    session-expiry path straight back to the login screen.
///
/// Watching the handshake also means a re-enrollment rebuilds this provider and
/// gives us a fresh, started controller — without it, a session expiry left the
/// stopped controller in place and telemetry never resumed until an app restart.
final trackingSyncProvider = Provider<TrackingSyncController>((ref) {
  final configAsync = ref.watch(mdmConfigProvider);
  final handshake = ref.watch(agentHandshakeProvider);
  final ready = configAsync.hasValue && handshake.valueOrNull == true;

  final controller = TrackingSyncController(
    configAsync.value ?? AppConfig.defaults(),
    autoStart: ready,
  );

  ref.onDispose(controller.dispose);

  return controller;
});

class TrackingSyncController {
  TrackingSyncController(this.config, {bool autoStart = true}) {
    if (autoStart && config.autoRefreshEnabled) {
      start();
    }
  }

  final AppConfig config;
  Timer? _timer;
  Timer? _watchdogTimer;
  bool _isRunning = false;

  /// Guards against a second post starting while the previous one is still
  /// retrying. With `retry_count` back-offs a single [_syncNow] can outlive a
  /// short `polling_interval_sec`, and overlapping posts would both stack up
  /// requests and reorder telemetry.
  bool _syncInFlight = false;

  late final _locationService =
      LocationService(extraSpoofPackages: config.spoofAppPackages);

  /// How long without a *successful* request before the session is treated as
  /// dead.
  ///
  /// This must always stay comfortably above the posting interval: the
  /// watchdog's job is to notice a loop that has stalled, not to expire a
  /// session that is simply waiting for its next scheduled slot. The previous
  /// flat 120s meant any `polling_interval_sec` above 120 (the config allows up
  /// to [AppConstants.maxPollingIntervalSec] = 300) was killed mid-wait: the
  /// device posted exactly once, the watchdog stopped both timers, and the user
  /// was logged out ~2 minutes later.
  Duration get _idleTimeout {
    const floor = Duration(seconds: AppConstants.sessionIdleTimeoutSec);
    final headroom = config.pollingInterval * 2 +
        const Duration(seconds: AppConstants.sessionIdleGraceSec);
    return headroom > floor ? headroom : floor;
  }

  void start() {
    if (_isRunning) return;
    _isRunning = true;

    debugPrint(
      '[TrackingSync] starting — posting every '
      '${config.pollingIntervalSec}s, session idle timeout '
      '${_idleTimeout.inSeconds}s.',
    );

    _syncNow();
    // A fixed-cadence periodic timer keeps posts on the configured wall-clock
    // schedule; `_syncInFlight` drops a tick rather than letting posts overlap.
    _timer = Timer.periodic(config.pollingInterval, (_) => _syncNow());

    _watchdogTimer = Timer.periodic(
      const Duration(seconds: AppConstants.sessionWatchdogTickSec),
      (_) {
        final lastTime = PayloadService.lastRequestTime;
        if (lastTime == null) return;

        final elapsed = DateTime.now().difference(lastTime);
        if (elapsed >= _idleTimeout) {
          debugPrint(
            '[TrackingSync] no successful request for ${elapsed.inSeconds}s '
            '(timeout ${_idleTimeout.inSeconds}s) — expiring session.',
          );
          stop();
          PayloadService.resetSession();
          PayloadService.onSessionExpired?.call();
        }
      },
    );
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
      // on schedule, and `location_status` in the payload explains the missing
      // coordinates.
      var status = await _locationService.checkStatus();

      GeoData? geo;
      SpoofReport? spoofReport;
      if (status == LocationPermissionStatus.granted) {
        try {
          final fix = await _locationService.getCurrentPosition(
            enableGeocoding: config.enableGeocoding,
          );
          spoofReport = fix.spoofReport;

          // A fix the detector doesn't believe is never posted as a location.
          // The post itself still goes out — dropping it would look identical
          // to a device that is simply offline, and the backend would lose the
          // one thing it most needs to know.
          if (spoofReport?.blocked(strict: config.strictSpoofBlocking) ?? false) {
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

      final payloadService = PayloadService(config);
      final payload = payloadService.buildPayload(
        geo: geo,
        locationStatus: status,
        spoofReport: spoofReport,
      );


      await payloadService.post(payload);
    } catch (e) {
      debugPrint('[TrackingSync] telemetry sync failed: $e');
    } finally {
      _syncInFlight = false;
    }
  }
}
