import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/geo_payload.dart';
import '../services/data_cache_service.dart';
import '../services/location_service.dart';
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

/// Native provisioning state of this app instance — whether it runs inside a
/// DPC-managed work profile (`profileOwner`) or on a fully-managed device
/// (`deviceOwner`). Used to gate work-profile-only affordances such as the
/// unenroll button. Falls back to [WorkProfileStatus.none] off Android.
final workProfileStatusProvider = FutureProvider<WorkProfileStatus>((ref) async {
  return MdmConfigService().getProvisioningState();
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
  return PayloadService(config).performHandoff();
});

/// Controls the active background tracking loop and posting telemetry payloads.
final trackingSyncProvider = Provider<TrackingSyncController>((ref) {
  final configAsync = ref.watch(mdmConfigProvider);
  final controller = TrackingSyncController(configAsync.value ?? AppConfig.defaults());
  
  ref.onDispose(() {
    controller.dispose();
  });
  
  return controller;
});

class TrackingSyncController {
  final AppConfig config;
  Timer? _timer;
  Timer? _watchdogTimer;
  bool _isRunning = false;

  final _locationService = LocationService();

  TrackingSyncController(this.config) {
    if (config.autoRefreshEnabled) {
      start();
    }
  }

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _syncNow();
    _timer = Timer.periodic(config.pollingInterval, (_) => _syncNow());
    
    // Periodically verify if the session has expired due to 120 seconds inactivity
    _watchdogTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final lastTime = PayloadService.lastRequestTime;
      if (lastTime != null) {
        final elapsed = DateTime.now().difference(lastTime).inSeconds;
        if (elapsed >= 120) {
          debugPrint('[TrackingSyncController] 120s Inactivity reached! Expiring session.');
          stop();
          PayloadService.resetSession();
          PayloadService.onSessionExpired?.call();
        }
      }
    });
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
    try {
      // A denied permission is not a reason to stop reporting: we still post
      // on schedule, and `location_status` in the payload explains the missing
      // coordinates.
      final status = await _locationService.checkStatus();

      GeoData? geo;
      if (status == LocationPermissionStatus.granted) {
        try {
          geo = await _locationService.getCurrentPosition(
            enableGeocoding: config.enableGeocoding,
          );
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
      );


      await payloadService.post(payload);
    } catch (e) {
      debugPrint('[TrackingSync] telemetry sync failed: $e');
    }
  }
}
