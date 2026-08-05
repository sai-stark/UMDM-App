import 'package:flutter/foundation.dart';

/// Rich, read-only device summary as returned by the UEM backend
/// (`GET /uemb/android/detailed-device-summary`). This mirrors a single entry
/// of the paged `content` array.
///
/// Every field is nullable and parsed defensively — the backend omits sections
/// for devices that don't report them, and we never want a missing key to crash
/// the detail screen.
@immutable
class DeviceSummary {
  const DeviceSummary({
    required this.id,
    this.profileId,
    this.platform,
    this.name,
    this.serialNo,
    this.deviceUser,
    this.userId,
    this.enrollmentTime,
    this.status,
    this.androidVersion,
    this.apiLevel,
    this.ownership,
    this.managementMode,
    this.policyCompliant,
    this.aerProfileName,
    this.securityPosture,
    this.model,
    this.memory,
    this.power,
    this.software,
    this.network,
    this.nonCompliance = const [],
    this.displays = const [],
  });

  final String id;

  /// UUID of the management profile applied to this device. This is what the
  /// profile lookup is keyed on — the app no longer carries a hardcoded id.
  final String? profileId;

  final String? platform;
  final String? name;
  final String? serialNo;

  /// The device's user as Android Enterprise names them, e.g.
  /// `enterprises/LC0123rq7u/users/113126822327673872752`. A Google resource
  /// name, not an id the console's own services accept — see [userId].
  final String? deviceUser;

  /// Keycloak id of the employee this device is assigned to, which is what the
  /// account lookup is keyed on (`GET /api/admin/users/{userId}`).
  ///
  /// Kept apart from [deviceUser] on purpose. They both name a person, but only
  /// this one is an id Keycloak will answer to, and sending the other would
  /// either 404 or, worse, match something unintended.
  final String? userId;
  final DateTime? enrollmentTime;
  final String? status;
  final String? androidVersion;
  final int? apiLevel;
  final String? ownership;
  final String? managementMode;
  final bool? policyCompliant;
  final String? aerProfileName;
  final String? securityPosture;

  final DeviceModelInfo? model;
  final DeviceMemoryInfo? memory;
  final DevicePowerInfo? power;
  final DeviceSoftwareInfo? software;
  final DeviceNetworkInfo? network;
  final List<NonComplianceDetail> nonCompliance;
  final List<DeviceDisplayInfo> displays;

  /// The short, human-friendly policy name (`fmd1`) trimmed from the full
  /// AER resource path (`enterprises/.../policies/fmd1`).
  String? get policyShortName {
    final n = aerProfileName;
    if (n == null) return null;
    final i = n.lastIndexOf('/');
    return i == -1 ? n : n.substring(i + 1);
  }

  factory DeviceSummary.fromJson(Map<String, dynamic> json) {
    return DeviceSummary(
      id: json['id'] as String? ?? '',
      // The backend has used a few spellings for the applied-profile id.
      profileId: _firstString(json, const [
        'profileId',
        'profile_id',
        'aerProfileId',
        'policyId',
      ]),
      platform: json['platform'] as String?,
      name: json['name'] as String?,
      serialNo: json['serialNo'] as String?,
      deviceUser: json['deviceUser'] as String?,
      // Spelled a few ways across console versions, as the profile id is.
      userId: _firstString(json, const [
        'userId',
        'user_id',
        'keycloakUserId',
      ]),
      enrollmentTime: _parseDate(json['enrollmentTime']),
      status: json['status'] as String?,
      androidVersion: json['androidVersion'] as String?,
      apiLevel: json['apiLevel'] as int?,
      ownership: json['ownership'] as String?,
      managementMode: json['managementMode'] as String?,
      policyCompliant: json['policyCompliant'] as bool?,
      aerProfileName: json['aerProfileName'] as String?,
      securityPosture: json['securityPosture'] as String?,
      model: json['modelInfo'] is Map
          ? DeviceModelInfo.fromJson(
              (json['modelInfo'] as Map).cast<String, dynamic>(),
            )
          : null,
      memory: json['memoryInfo'] is Map
          ? DeviceMemoryInfo.fromJson(
              (json['memoryInfo'] as Map).cast<String, dynamic>(),
            )
          : null,
      power: json['powerManagementInfo'] is Map
          ? DevicePowerInfo.fromJson(
              (json['powerManagementInfo'] as Map).cast<String, dynamic>(),
            )
          : null,
      software: json['softwareInfo'] is Map
          ? DeviceSoftwareInfo.fromJson(
              (json['softwareInfo'] as Map).cast<String, dynamic>(),
            )
          : null,
      network: json['networkInfo'] is Map
          ? DeviceNetworkInfo.fromJson(
              (json['networkInfo'] as Map).cast<String, dynamic>(),
            )
          : null,
      nonCompliance: (json['nonComplianceDetails'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(
                (e) => NonComplianceDetail.fromJson(e.cast<String, dynamic>()),
              )
              .toList() ??
          const [],
      displays: (json['displays'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map((e) => DeviceDisplayInfo.fromJson(e.cast<String, dynamic>()))
              .toList() ??
          const [],
    );
  }
}

@immutable
class DeviceModelInfo {
  const DeviceModelInfo({
    this.deviceType,
    this.productName,
    this.manufacturer,
    this.modelName,
  });

  final String? deviceType;
  final String? productName;
  final String? manufacturer;
  final String? modelName;

  factory DeviceModelInfo.fromJson(Map<String, dynamic> json) {
    return DeviceModelInfo(
      deviceType: json['deviceType'] as String?,
      productName: json['productName'] as String?,
      manufacturer: json['manufacturer'] as String?,
      modelName: json['modelName'] as String?,
    );
  }
}

@immutable
class DeviceMemoryInfo {
  const DeviceMemoryInfo({
    this.totalRam,
    this.ramUsed,
    this.ramUsedPercent,
    this.totalInternalStorage,
    this.externalStorageTotal,
    this.externalStorageFree,
  });

  final int? totalRam;
  final int? ramUsed;
  final int? ramUsedPercent;
  final int? totalInternalStorage;
  final int? externalStorageTotal;
  final int? externalStorageFree;

  /// Fraction of primary (external) storage in use, 0..1, or null if unknown.
  double? get storageUsedFraction {
    final total = externalStorageTotal;
    final free = externalStorageFree;
    if (total == null || free == null || total == 0) return null;
    return (total - free) / total;
  }

  factory DeviceMemoryInfo.fromJson(Map<String, dynamic> json) {
    return DeviceMemoryInfo(
      totalRam: _toInt(json['totalRam']),
      ramUsed: _toInt(json['ramUsed']),
      ramUsedPercent: _toInt(json['ramUsedPercent']),
      totalInternalStorage: _toInt(json['totalInternalStorage']),
      externalStorageTotal: _toInt(json['externalStorageTotal']),
      externalStorageFree: _toInt(json['externalStorageFree']),
    );
  }
}

@immutable
class DevicePowerInfo {
  const DevicePowerInfo({
    this.batteryLevel,
    this.isCharging,
    this.isBatteryLow,
  });

  final int? batteryLevel;
  final bool? isCharging;
  final bool? isBatteryLow;

  factory DevicePowerInfo.fromJson(Map<String, dynamic> json) {
    return DevicePowerInfo(
      batteryLevel: _toInt(json['batteryLevel']),
      isCharging: json['isCharging'] as bool?,
      isBatteryLow: json['isBatteryLow'] as bool?,
    );
  }
}

@immutable
class DeviceSoftwareInfo {
  const DeviceSoftwareInfo({
    this.androidBuildNumber,
    this.securityPatchLevel,
    this.bootloaderVersion,
    this.deviceKernelVersion,
    this.primaryLanguageCode,
    this.androidDevicePolicyVersionName,
    this.systemUpdateStatus,
  });

  final String? androidBuildNumber;
  final String? securityPatchLevel;
  final String? bootloaderVersion;
  final String? deviceKernelVersion;
  final String? primaryLanguageCode;
  final String? androidDevicePolicyVersionName;
  final String? systemUpdateStatus;

  factory DeviceSoftwareInfo.fromJson(Map<String, dynamic> json) {
    final update = json['systemUpdateInfo'];
    return DeviceSoftwareInfo(
      androidBuildNumber: json['androidBuildNumber'] as String?,
      securityPatchLevel: json['securityPatchLevel'] as String?,
      bootloaderVersion: json['bootloaderVersion'] as String?,
      deviceKernelVersion: json['deviceKernelVersion'] as String?,
      primaryLanguageCode: json['primaryLanguageCode'] as String?,
      androidDevicePolicyVersionName:
          json['androidDevicePolicyVersionName'] as String?,
      systemUpdateStatus:
          update is Map ? update['updateStatus'] as String? : null,
    );
  }
}

@immutable
class DeviceNetworkInfo {
  const DeviceNetworkInfo({
    this.imei,
    this.wifiMacAddress,
    this.networkOperatorName,
    this.sims = const [],
  });

  final String? imei;
  final String? wifiMacAddress;
  final String? networkOperatorName;
  final List<DeviceSimInfo> sims;

  factory DeviceNetworkInfo.fromJson(Map<String, dynamic> json) {
    return DeviceNetworkInfo(
      imei: json['imei'] as String?,
      wifiMacAddress: json['wifiMacAddress'] as String?,
      networkOperatorName: json['networkOperatorName'] as String?,
      sims: (json['telephonyInfos'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map((e) => DeviceSimInfo.fromJson(e.cast<String, dynamic>()))
              .toList() ??
          const [],
    );
  }
}

@immutable
class DeviceSimInfo {
  const DeviceSimInfo({
    this.iccId,
    this.carrierName,
    this.activationState,
    this.configMode,
  });

  final String? iccId;
  final String? carrierName;
  final String? activationState;
  final String? configMode;

  factory DeviceSimInfo.fromJson(Map<String, dynamic> json) {
    return DeviceSimInfo(
      iccId: json['iccId'] as String?,
      carrierName: json['carrierName'] as String?,
      activationState: json['activationState'] as String?,
      configMode: json['configMode'] as String?,
    );
  }
}

@immutable
class NonComplianceDetail {
  const NonComplianceDetail({
    this.packageName,
    this.settingName,
    this.fieldPath,
    this.nonComplianceReason,
  });

  final String? packageName;
  final String? settingName;
  final String? fieldPath;
  final String? nonComplianceReason;

  factory NonComplianceDetail.fromJson(Map<String, dynamic> json) {
    return NonComplianceDetail(
      packageName: json['packageName'] as String?,
      settingName: json['settingName'] as String?,
      fieldPath: json['fieldPath'] as String?,
      nonComplianceReason: json['nonComplianceReason'] as String?,
    );
  }
}

@immutable
class DeviceDisplayInfo {
  const DeviceDisplayInfo({
    this.name,
    this.refreshRate,
    this.state,
    this.width,
    this.height,
    this.density,
  });

  final String? name;
  final int? refreshRate;
  final String? state;
  final int? width;
  final int? height;
  final int? density;

  factory DeviceDisplayInfo.fromJson(Map<String, dynamic> json) {
    return DeviceDisplayInfo(
      name: json['name'] as String?,
      refreshRate: _toInt(json['refreshRate']),
      state: json['state'] as String?,
      width: _toInt(json['width']),
      height: _toInt(json['height']),
      density: _toInt(json['density']),
    );
  }
}

// ── shared parse helpers ─────────────────────────────────────────────────────

/// First non-empty string among [keys], or null when the backend omits them all.
String? _firstString(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value is String && value.isNotEmpty) return value;
  }
  return null;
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
