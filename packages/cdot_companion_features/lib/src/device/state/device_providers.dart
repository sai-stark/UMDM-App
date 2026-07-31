import 'dart:async';

import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../services/background_tracking_service.dart';
import '../services/clock_sync_service.dart';
import '../services/data_cache_service.dart';
import '../services/location_spoof_detector.dart';
import '../services/mdm_config_service.dart';
import '../services/payload_service.dart';
import '../services/tracking_sync_controller.dart';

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

/// The session every console call is made with. Watched once the device is
/// enrolled; on the first run it generates the hardware DPoP key, mints and
/// publishes the `agentId` Keyed App State event, assembles the integrity
/// payload and performs the hardened handoff, logging each phase under
/// `[Handshake]`.
///
/// Cheap to re-watch, which matters because it is the root [retryDeviceData]
/// invalidates: [PayloadService.ensureSession] hands back the token already in
/// hand until it expires, so a pull-to-refresh re-fetches the data without
/// re-running the handshake behind it. Only an expired or refused session costs
/// a round trip — a refresh where the deployment has that endpoint, a full
/// handoff otherwise.
final agentHandshakeProvider = FutureProvider<bool>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  // The handoff's first proof is only accepted if its `iat` is close enough to
  // the server's clock, so the time chain has to have run before it is signed.
  await ref.watch(clockSyncProvider.future);
  return PayloadService(config).ensureSession();
});

/// Ensures the background telemetry service is up, and relays managed-config
/// changes to it.
///
/// The loop itself does **not** run here. It lives in the foreground service's
/// own isolate — see [BackgroundTrackingService] — because that is the only
/// place it survives the app being backgrounded, swiped away or rebooted, and
/// because a second copy in this isolate would hold a second [PayloadService]
/// session that neither side could see.
///
/// What this provider still owns is the relay: the
/// `ACTION_APPLICATION_RESTRICTIONS_CHANGED` broadcast is received by an
/// Activity-scoped receiver the service cannot subscribe to, so a newly pushed
/// `polling_interval_sec` reaches the loop only if the UI forwards it.
final backgroundTrackingProvider = FutureProvider<bool>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);

  await BackgroundTrackingService.markEnrolled();
  BackgroundTrackingService.reloadConfig();

  debugPrint(
    '[BackgroundTracking] service ensured — cadence '
    '${config.pollingIntervalSec}s, auto-refresh ${config.autoRefreshEnabled}.',
  );
  return BackgroundTrackingService.isRunning();
});

/// The most recent pass of the background loop, as reported by the service.
///
/// This is how screens show telemetry state without posting anything
/// themselves. Null until the service reports its first cycle.
final lastTrackingCycleProvider = StreamProvider<TrackingCycleResult>((ref) {
  return BackgroundTrackingService.cycles();
});
