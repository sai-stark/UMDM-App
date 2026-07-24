import 'package:flutter/foundation.dart';

/// A single application installed on the device, as returned by the UEM console
/// (`GET /{platform}/devices/{deviceId}/applications`). Mirrors one entry of the
/// paged `content` array.
///
/// Every field but [id] is nullable and parsed defensively — the backend can
/// omit sections, and a missing key must never crash the apps screen.
@immutable
class DeviceApplication {
  const DeviceApplication({
    required this.id,
    this.applicationType,
    this.name,
    this.packageName,
    this.displayName,
    this.versionCode,
    this.versionName,
    this.applicationSource,
    this.state,
    this.userFacingType,
    this.packageSha256Hash,
    this.signingKeyCertFingerprints = const [],
    this.isAddedByMDMServer = false,
    this.creationTime,
    this.modificationTime,
  });

  final String id;
  final String? applicationType;
  final String? name;
  final String? packageName;
  final String? displayName;
  final int? versionCode;
  final String? versionName;
  final String? applicationSource;
  final String? state;
  final String? userFacingType;
  final String? packageSha256Hash;
  final List<String> signingKeyCertFingerprints;
  final bool isAddedByMDMServer;
  final DateTime? creationTime;
  final DateTime? modificationTime;

  /// The best human-readable label for a row: display name, then name, then
  /// the package id, then a generic fallback.
  String get label {
    for (final v in [displayName, name, packageName]) {
      if (v != null && v.trim().isNotEmpty) return v;
    }
    return 'App';
  }

  bool get isInstalled => state == 'INSTALLED';
  bool get isUserFacing => userFacingType == 'USER_FACING';
  bool get isSystemApp => applicationSource == 'SYSTEM_APP_FACTORY_VERSION';

  factory DeviceApplication.fromJson(Map<String, dynamic> json) {
    return DeviceApplication(
      id: json['id'] as String? ?? '',
      applicationType: json['applicationType'] as String?,
      name: json['name'] as String?,
      packageName: json['packageName'] as String?,
      displayName: json['displayName'] as String?,
      versionCode: _toInt(json['versionCode']),
      versionName: json['versionName'] as String?,
      applicationSource: json['applicationSource'] as String?,
      state: json['state'] as String?,
      userFacingType: json['userFacingType'] as String?,
      packageSha256Hash: json['packageSha256Hash'] as String?,
      signingKeyCertFingerprints: (json['signingKeyCertFingerprints'] as List?)
              ?.whereType<String>()
              .toList() ??
          const [],
      isAddedByMDMServer: json['isAddedByMDMServer'] as bool? ?? false,
      creationTime: _parseDate(json['creationTime']),
      modificationTime: _parseDate(json['modificationTime']),
    );
  }
}

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  return DateTime.tryParse(value)?.toLocal();
}

int? _toInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
