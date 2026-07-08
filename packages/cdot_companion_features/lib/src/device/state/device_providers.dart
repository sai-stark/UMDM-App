import 'dart:async';

import 'package:cdot_core/cdot_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/device_payload.dart';
import '../services/battery_service.dart';
import '../services/device_service.dart';
import '../services/location_service.dart';
import '../services/mdm_config_service.dart';
import '../services/payload_service.dart';

final mockComplianceChecksProvider =
    FutureProvider<List<ComplianceCheck>>((ref) async {
  await Future<void>.delayed(const Duration(milliseconds: 500));
  return const [
    ComplianceCheck(
      id: 'screen_lock',
      title: 'Screen lock set',
      description: 'Your device requires a passcode, PIN, or biometric.',
      passing: true,
    ),
    ComplianceCheck(
      id: 'os_version',
      title: 'OS up to date',
      description: 'Android 15 meets the minimum required version.',
      passing: true,
    ),
    ComplianceCheck(
      id: 'encryption',
      title: 'Storage encrypted',
      description: 'File-level encryption is enabled.',
      passing: true,
    ),
    ComplianceCheck(
      id: 'required_apps',
      title: 'Required apps installed',
      description: 'Install "Training" to return to compliance.',
      passing: false,
      fixActionLabel: 'Install Training',
      fixActionRoute: '/apps/4',
    ),
    ComplianceCheck(
      id: 'unknown_sources',
      title: 'Unknown sources disabled',
      description: 'Installs from unknown sources are blocked.',
      passing: true,
    ),
  ];
});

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

/// One-shot post-enrollment agent handshake (Phases 3–5). Watched once the
/// device is enrolled — it generates the hardware DPoP key, mints and publishes
/// the `agent_uuid` Keyed App State event, assembles the integrity payload and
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

  final _deviceService = DeviceService();
  final _batteryService = BatteryService();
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
      final status = await _locationService.checkStatus();
      if (status != LocationPermissionStatus.granted) return;

      final geo = await _locationService.getCurrentPosition(
        enableGeocoding: config.enableGeocoding,
      );

      final deviceSnapshot = await _deviceService.collect(
        collectSerial: config.collectSerial,
      );
      final battery = await _batteryService.collect();
      
      final mergedSnapshot = DeviceSnapshot(
        isAndroid: deviceSnapshot.isAndroid,
        deviceInfo: deviceSnapshot.deviceInfo,
        osInfo: deviceSnapshot.osInfo,
        batteryInfo: battery,
        storageInfo: deviceSnapshot.storageInfo,
        appInfo: deviceSnapshot.appInfo,
        displayInfo: deviceSnapshot.displayInfo,
      );

      final payloadService = PayloadService(config);
      final payload = payloadService.buildPayload(device: mergedSnapshot, geo: geo);
      
      await payloadService.post(payload);
    } catch (e) {
      debugPrint('[TrackingSync] telemetry sync failed: $e');
    }
  }
}
