import 'package:flutter/foundation.dart';

/// One package as the device's own package manager reports it.
///
/// This is the local counterpart to [DeviceApplication], which is what the UEM
/// console last synced. The two are compared to find packages the console has
/// not seen yet.
@immutable
class InstalledApp {
  const InstalledApp({
    required this.packageName,
    required this.label,
    this.versionName,
    this.versionCode,
    this.systemApp = false,
    this.launchable = false,
    this.enabled = true,
    this.firstInstallTime,
    this.lastUpdateTime,
  });

  final String packageName;
  final String label;
  final String? versionName;
  final int? versionCode;

  /// A factory system package that has never been updated. Updated system apps
  /// report false — the user thinks of those as ordinary apps.
  final bool systemApp;

  /// The package owns a launcher activity, i.e. the user can open it.
  final bool launchable;

  final bool enabled;
  final DateTime? firstInstallTime;
  final DateTime? lastUpdateTime;

  factory InstalledApp.fromChannel(Map<Object?, Object?> map) {
    return InstalledApp(
      packageName: map['packageName'] as String? ?? '',
      label: (map['label'] as String?)?.trim().isNotEmpty == true
          ? map['label'] as String
          : map['packageName'] as String? ?? '',
      versionName: map['versionName'] as String?,
      versionCode: _toInt(map['versionCode']),
      systemApp: map['systemApp'] as bool? ?? false,
      launchable: map['launchable'] as bool? ?? false,
      enabled: map['enabled'] as bool? ?? true,
      firstInstallTime: _epochMillis(map['firstInstallTime']),
      lastUpdateTime: _epochMillis(map['lastUpdateTime']),
    );
  }
}

DateTime? _epochMillis(Object? value) {
  final ms = _toInt(value);
  if (ms == null || ms <= 0) return null;
  return DateTime.fromMillisecondsSinceEpoch(ms);
}

int? _toInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
