import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../models/device_payload.dart';

/// Collects device hardware, OS, app-version, and storage telemetry.
/// Every platform call is wrapped in try-catch; failures return null / "Unknown".
class DeviceService {
  static const MethodChannel _storageChannel =
      MethodChannel('com.cdot.guard_device_track/storage');

  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  Future<DeviceSnapshot> collect({required bool collectSerial}) async {
    if (Platform.isAndroid) {
      return _collectAndroid(collectSerial: collectSerial);
    } else if (Platform.isIOS) {
      return _collectIos(collectSerial: collectSerial);
    }
    // Unsupported platform — return safe defaults.
    return _fallback();
  }

  /// Per-device, per-signing-key stable identifier (Android SSAID /
  /// `Settings.Secure.ANDROID_ID`). Survives uninstall + reinstall as long as
  /// the app is signed with the same key; only changes on factory reset, a new
  /// user profile, or a different signing certificate. Returns null on iOS or
  /// if the platform call fails, so callers can fall back to a random id.
  Future<String?> androidId() async {
    if (!Platform.isAndroid) return null;
    try {
      final id = await _storageChannel.invokeMethod<String>('getAndroidId');
      return (id == null || id.isEmpty) ? null : id;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  // ── Android ────────────────────────────────────────────────────────────────

  Future<DeviceSnapshot> _collectAndroid({required bool collectSerial}) async {
    AndroidDeviceInfo? info;
    try {
      info = await _deviceInfo.androidInfo;
    } catch (_) {}

    PackageInfo? pkg;
    try {
      pkg = await PackageInfo.fromPlatform();
    } catch (_) {}

    final storage = await _collectStorage();

    return DeviceSnapshot(
      isAndroid: true,
      deviceInfo: DeviceInfo(
        brand: info?.brand,
        model: info?.model,
        manufacturer: info?.manufacturer,
        hardware: info?.hardware,
        serialNumber: null,
        playIntegrityToken: null,
      ),
      osInfo: OsInfo(
        version: info?.version.release,
        sdk: info?.version.sdkInt,
        buildNumber: info?.id,
        kernelVersion: null,
      ),
      batteryInfo: const BatteryInfo(), // populated by BatteryService
      storageInfo: storage,
      appInfo: AppInfo(
        version: pkg?.version ?? 'Unknown',
        buildNumber: pkg?.buildNumber ?? 'Unknown',
        packageName: pkg?.packageName ?? 'Unknown',
      ),
      displayInfo: const DisplayInfo(
        widthPx: 0,
        heightPx: 0,
        pixelRatio: 1,
        orientation: 'Unknown',
      ),
    );
  }

  // ── iOS ────────────────────────────────────────────────────────────────────

  Future<DeviceSnapshot> _collectIos({required bool collectSerial}) async {
    IosDeviceInfo? info;
    try {
      info = await _deviceInfo.iosInfo;
    } catch (_) {}

    PackageInfo? pkg;
    try {
      pkg = await PackageInfo.fromPlatform();
    } catch (_) {}

    final storage = await _collectStorage();

    return DeviceSnapshot(
      isAndroid: false,
      deviceInfo: DeviceInfo(
        name: info?.name,
        model: info?.model,
        localizedModel: info?.localizedModel,
        serialNumber:
            collectSerial ? _safeSerial(info?.identifierForVendor) : null,
      ),
      osInfo: OsInfo(
        version: info?.systemVersion,
        buildNumber: null,
        systemName: info?.systemName,
      ),
      batteryInfo: const BatteryInfo(),
      storageInfo: storage,
      appInfo: AppInfo(
        version: pkg?.version ?? 'Unknown',
        buildNumber: pkg?.buildNumber ?? 'Unknown',
        packageName: pkg?.packageName ?? 'Unknown',
      ),
      displayInfo: const DisplayInfo(
        widthPx: 0,
        heightPx: 0,
        pixelRatio: 1,
        orientation: 'Unknown',
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String? _safeSerial(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'unknown') return null;
    return raw;
  }

  Future<StorageInfo> _collectStorage() async {
    try {
      final result = await _storageChannel
          .invokeMethod<Map<Object?, Object?>>('getStorageInfo');
      if (result == null) return const StorageInfo();
      return StorageInfo(
        totalBytes: result['total'] as int?,
        availableBytes: result['available'] as int?,
      );
    } catch (_) {
      return const StorageInfo();
    }
  }

  DeviceSnapshot _fallback() => DeviceSnapshot(
        isAndroid: Platform.isAndroid,
        deviceInfo: const DeviceInfo(),
        osInfo: const OsInfo(),
        batteryInfo: const BatteryInfo(),
        storageInfo: const StorageInfo(),
        appInfo: const AppInfo(
          version: 'Unknown',
          buildNumber: 'Unknown',
          packageName: 'Unknown',
        ),
        displayInfo: const DisplayInfo(
          widthPx: 0,
          heightPx: 0,
          pixelRatio: 1,
          orientation: 'Unknown',
        ),
      );
}
