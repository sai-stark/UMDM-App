// Value objects for the device telemetry shown on the Device screens.
//
// These are display models only — the telemetry payload carries location data
// alone, so nothing here is serialised to JSON.

class DeviceInfo {
  // Android
  final String? brand;
  final String? model;
  final String? manufacturer;
  final String? hardware;
  // iOS
  final String? name;
  final String? localizedModel;
  // Shared (MDM-gated)
  final String? serialNumber;
  // App Check Token (replaces Android ID)
  final String? playIntegrityToken;

  const DeviceInfo({
    this.brand,
    this.model,
    this.manufacturer,
    this.hardware,
    this.name,
    this.localizedModel,
    this.serialNumber,
    this.playIntegrityToken,
  });
}

class OsInfo {
  final String? version;
  final int? sdk; // Android
  final String? buildNumber;
  final String? kernelVersion; // Android
  final String? systemName; // iOS

  const OsInfo({
    this.version,
    this.sdk,
    this.buildNumber,
    this.kernelVersion,
    this.systemName,
  });
}

class BatteryInfo {
  final int? level;
  final String? status; // charging | discharging | full | unknown
  final String? health; // Android only
  final double? temperature; // optional

  const BatteryInfo({
    this.level,
    this.status,
    this.health,
    this.temperature,
  });
}

class StorageInfo {
  final int? totalBytes;
  final int? availableBytes;

  const StorageInfo({this.totalBytes, this.availableBytes});

  String get totalDisplay => totalBytes != null
      ? '${(totalBytes! / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB'
      : 'N/A';

  String get availableDisplay => availableBytes != null
      ? '${(availableBytes! / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB'
      : 'N/A';
}

class AppInfo {
  final String version;
  final String buildNumber;
  final String packageName;

  const AppInfo({
    required this.version,
    required this.buildNumber,
    required this.packageName,
  });
}

class DisplayInfo {
  final double widthPx;
  final double heightPx;
  final double pixelRatio;
  final String orientation;

  const DisplayInfo({
    required this.widthPx,
    required this.heightPx,
    required this.pixelRatio,
    required this.orientation,
  });
}

/// The full device snapshot shown on the Device screens.
class DeviceSnapshot {
  final bool isAndroid;
  final DeviceInfo deviceInfo;
  final OsInfo osInfo;
  final BatteryInfo batteryInfo;
  final StorageInfo storageInfo;
  final AppInfo appInfo;
  final DisplayInfo displayInfo;

  const DeviceSnapshot({
    required this.isAndroid,
    required this.deviceInfo,
    required this.osInfo,
    required this.batteryInfo,
    required this.storageInfo,
    required this.appInfo,
    required this.displayInfo,
  });
}
