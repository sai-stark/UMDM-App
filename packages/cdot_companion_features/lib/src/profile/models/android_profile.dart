import 'package:flutter/foundation.dart';

/// Read-only view of an Android management profile as returned by the UEM
/// backend (`GET /uemb/android/profiles/{id}`).
///
/// The backend response is large and deeply nested; this model captures the
/// slices the end-user profile screen surfaces. Every field is nullable and
/// parsed defensively so a missing policy block never crashes the screen.
@immutable
class AndroidProfile {
  const AndroidProfile({
    required this.id,
    this.profileType,
    this.name,
    this.description,
    this.status,
    this.version,
    this.deviceCount,
    this.managementMode,
    this.shortSupportMessage,
    this.longSupportMessage,
    this.creationTime,
    this.modificationTime,
    this.commonSettings,
    this.theme,
    this.passcode,
    this.applications = const [],
    this.restrictions,
  });

  final String id;
  final String? profileType;
  final String? name;
  final String? description;
  final String? status;
  final int? version;
  final int? deviceCount;
  final String? managementMode;
  final String? shortSupportMessage;
  final String? longSupportMessage;
  final DateTime? creationTime;
  final DateTime? modificationTime;

  final CommonSettingsPolicy? commonSettings;
  final DeviceThemePolicy? theme;
  final PasscodePolicy? passcode;
  final List<ApplicationPolicy> applications;
  final ProfileRestrictions? restrictions;

  factory AndroidProfile.fromJson(Map<String, dynamic> json) {
    return AndroidProfile(
      id: json['id'] as String? ?? '',
      profileType: json['profileType'] as String?,
      name: json['name'] as String?,
      description: json['description'] as String?,
      status: json['status'] as String?,
      version: _toInt(json['version']),
      deviceCount: _toInt(json['deviceCount']),
      managementMode: json['managementMode'] as String?,
      shortSupportMessage: json['shortSupportMessage'] as String?,
      longSupportMessage: json['longSupportMessage'] as String?,
      creationTime: _parseDate(json['creationTime']),
      modificationTime: _parseDate(json['modificationTime']),
      commonSettings: json['commonSettingsPolicy'] is Map
          ? CommonSettingsPolicy.fromJson(
              (json['commonSettingsPolicy'] as Map).cast<String, dynamic>(),
            )
          : null,
      theme: json['deviceThemePolicy'] is Map
          ? DeviceThemePolicy.fromJson(
              (json['deviceThemePolicy'] as Map).cast<String, dynamic>(),
            )
          : null,
      passcode: json['passcodePolicy'] is Map
          ? PasscodePolicy.fromJson(
              (json['passcodePolicy'] as Map).cast<String, dynamic>(),
            )
          : null,
      applications: (json['applicationPolicies'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map((e) => ApplicationPolicy.fromJson(e.cast<String, dynamic>()))
              .toList() ??
          const [],
      restrictions: json['restrictions'] is Map
          ? ProfileRestrictions.fromJson(
              (json['restrictions'] as Map).cast<String, dynamic>(),
            )
          : null,
    );
  }
}

@immutable
class CommonSettingsPolicy {
  const CommonSettingsPolicy({
    this.defaultAppPerms,
    this.disableScreenCapture,
    this.systemUpdate,
    this.systemUpdateScheduleFrom,
    this.systemUpdateScheduleTo,
    this.freezePeriods = const [],
  });

  final String? defaultAppPerms;
  final bool? disableScreenCapture;
  final String? systemUpdate;
  final String? systemUpdateScheduleFrom;
  final String? systemUpdateScheduleTo;
  final List<FreezePeriod> freezePeriods;

  factory CommonSettingsPolicy.fromJson(Map<String, dynamic> json) {
    final update = json['systemUpdatePolicy'];
    final updateMap = update is Map
        ? update.cast<String, dynamic>()
        : const <String, dynamic>{};
    return CommonSettingsPolicy(
      defaultAppPerms: json['defaultAppPerms'] as String?,
      disableScreenCapture: json['disableScreenCapture'] as bool?,
      systemUpdate: updateMap['systemUpdate'] as String?,
      systemUpdateScheduleFrom:
          updateMap['systemUpdateScheduleFrom'] as String?,
      systemUpdateScheduleTo: updateMap['systemUpdateScheduleTo'] as String?,
      freezePeriods: (updateMap['freezePeriods'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map((e) => FreezePeriod.fromJson(e.cast<String, dynamic>()))
              .toList() ??
          const [],
    );
  }
}

@immutable
class FreezePeriod {
  const FreezePeriod({this.startLabel, this.endLabel});

  final String? startLabel;
  final String? endLabel;

  factory FreezePeriod.fromJson(Map<String, dynamic> json) {
    return FreezePeriod(
      startLabel: _monthDay(json['startDate']),
      endLabel: _monthDay(json['endDate']),
    );
  }

  static String? _monthDay(Object? value) {
    if (value is! Map) return null;
    final day = _toInt(value['day']);
    final month = _toInt(value['month']);
    if (day == null || month == null) return null;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final name = (month >= 1 && month <= 12) ? months[month - 1] : '$month';
    return '$name $day';
  }
}

@immutable
class DeviceThemePolicy {
  const DeviceThemePolicy({
    this.appNamesColor,
    this.iconSize,
    this.screenSignature,
    this.screenOrientation,
  });

  final String? appNamesColor;
  final String? iconSize;
  final String? screenSignature;
  final String? screenOrientation;

  factory DeviceThemePolicy.fromJson(Map<String, dynamic> json) {
    return DeviceThemePolicy(
      appNamesColor: json['appNamesColor'] as String?,
      iconSize: json['iconSize'] as String?,
      screenSignature: json['screenSignature'] as String?,
      screenOrientation: json['screenOrientation'] as String?,
    );
  }
}

@immutable
class PasscodePolicy {
  const PasscodePolicy({this.complexity, this.strongAuthRequiredTimeout});

  final String? complexity;
  final String? strongAuthRequiredTimeout;

  factory PasscodePolicy.fromJson(Map<String, dynamic> json) {
    return PasscodePolicy(
      complexity: json['complexity'] as String?,
      strongAuthRequiredTimeout: json['strongAuthRequiredTimeout'] as String?,
    );
  }
}

@immutable
class ApplicationPolicy {
  const ApplicationPolicy({
    this.applicationName,
    this.packageName,
    this.applicationVersion,
    this.installType,
    this.defaultPermission,
    this.disabled,
    this.modificationTime,
  });

  final String? applicationName;
  final String? packageName;
  final String? applicationVersion;
  final String? installType;
  final String? defaultPermission;
  final bool? disabled;

  /// When this policy was last edited. A profile can carry several policies for
  /// the same package (one per published version); this is what picks the one
  /// actually in force.
  final DateTime? modificationTime;

  factory ApplicationPolicy.fromJson(Map<String, dynamic> json) {
    return ApplicationPolicy(
      applicationName: json['applicationName'] as String?,
      packageName: json['packageName'] as String?,
      applicationVersion: json['applicationVersion'] as String?,
      installType: json['installType'] as String?,
      defaultPermission: json['defaultPermission'] as String?,
      disabled: json['disabled'] as bool?,
      modificationTime: _parseDate(json['modificationTime']),
    );
  }
}

@immutable
class ProfileRestrictions {
  const ProfileRestrictions({this.entries = const []});

  /// Flattened list of restriction flags for direct rendering.
  final List<RestrictionEntry> entries;

  factory ProfileRestrictions.fromJson(Map<String, dynamic> json) {
    final entries = <RestrictionEntry>[];

    void collect(Object? block, Map<String, String> labels) {
      if (block is! Map) return;
      final map = block.cast<String, dynamic>();
      labels.forEach((key, label) {
        final value = map[key];
        if (value is bool) {
          entries.add(RestrictionEntry(label: label, blocked: value));
        }
      });
    }

    collect(json['miscellaneous'], const {
      'disableAddUser': 'Add users',
      'disableModifyAccounts': 'Modify accounts',
      'disableFactoryReset': 'Factory reset',
    });
    collect(json['network'], const {
      'disableAirplaneMode': 'Airplane mode',
      'disableRoamingData': 'Roaming data',
      'disableVpnConfig': 'VPN configuration',
      'disableWifiDirect': 'Wi-Fi Direct',
    });

    return ProfileRestrictions(entries: entries);
  }
}

@immutable
class RestrictionEntry {
  const RestrictionEntry({required this.label, required this.blocked});

  final String label;

  /// True when the corresponding `disable*` flag is set, i.e. the capability
  /// is blocked by policy.
  final bool blocked;
}

// ── shared parse helpers ─────────────────────────────────────────────────────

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
