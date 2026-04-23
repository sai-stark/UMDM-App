import 'package:meta/meta.dart';

import '../enums/compliance_state.dart';
import '../enums/device_mode.dart';
import '../enums/enrollment_type.dart';

@immutable
class Device {
  const Device({
    required this.id,
    required this.model,
    required this.manufacturer,
    required this.serialNumber,
    required this.osVersion,
    required this.mode,
    required this.complianceState,
    required this.enrollmentType,
    required this.enrolledAt,
    required this.enterpriseName,
    required this.enrolledBy,
    this.ipAddress,
    this.connectionType,
    this.storageUsedBytes,
    this.storageTotalBytes,
    this.batteryPercent,
  });

  final String id;
  final String model;
  final String manufacturer;
  final String serialNumber;
  final String osVersion;
  final DeviceMode mode;
  final ComplianceState complianceState;
  final EnrollmentType enrollmentType;
  final DateTime enrolledAt;
  final String enterpriseName;
  final String enrolledBy;
  final String? ipAddress;
  final String? connectionType;
  final int? storageUsedBytes;
  final int? storageTotalBytes;
  final int? batteryPercent;

  double? get storageUsedFraction {
    if (storageUsedBytes == null ||
        storageTotalBytes == null ||
        storageTotalBytes == 0) {
      return null;
    }
    return storageUsedBytes! / storageTotalBytes!;
  }

  /// Returns the IP address with the last octet masked for privacy.
  String? get maskedIpAddress {
    final ip = ipAddress;
    if (ip == null) return null;
    final parts = ip.split('.');
    if (parts.length != 4) return ip;
    return '${parts[0]}.${parts[1]}.${parts[2]}.***';
  }

  Device copyWith({
    String? id,
    String? model,
    String? manufacturer,
    String? serialNumber,
    String? osVersion,
    DeviceMode? mode,
    ComplianceState? complianceState,
    EnrollmentType? enrollmentType,
    DateTime? enrolledAt,
    String? enterpriseName,
    String? enrolledBy,
    String? ipAddress,
    String? connectionType,
    int? storageUsedBytes,
    int? storageTotalBytes,
    int? batteryPercent,
  }) {
    return Device(
      id: id ?? this.id,
      model: model ?? this.model,
      manufacturer: manufacturer ?? this.manufacturer,
      serialNumber: serialNumber ?? this.serialNumber,
      osVersion: osVersion ?? this.osVersion,
      mode: mode ?? this.mode,
      complianceState: complianceState ?? this.complianceState,
      enrollmentType: enrollmentType ?? this.enrollmentType,
      enrolledAt: enrolledAt ?? this.enrolledAt,
      enterpriseName: enterpriseName ?? this.enterpriseName,
      enrolledBy: enrolledBy ?? this.enrolledBy,
      ipAddress: ipAddress ?? this.ipAddress,
      connectionType: connectionType ?? this.connectionType,
      storageUsedBytes: storageUsedBytes ?? this.storageUsedBytes,
      storageTotalBytes: storageTotalBytes ?? this.storageTotalBytes,
      batteryPercent: batteryPercent ?? this.batteryPercent,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Device &&
          other.id == id &&
          other.model == model &&
          other.manufacturer == manufacturer &&
          other.serialNumber == serialNumber &&
          other.osVersion == osVersion &&
          other.mode == mode &&
          other.complianceState == complianceState &&
          other.enrollmentType == enrollmentType &&
          other.enrolledAt == enrolledAt &&
          other.enterpriseName == enterpriseName &&
          other.enrolledBy == enrolledBy &&
          other.ipAddress == ipAddress &&
          other.connectionType == connectionType &&
          other.storageUsedBytes == storageUsedBytes &&
          other.storageTotalBytes == storageTotalBytes &&
          other.batteryPercent == batteryPercent);

  @override
  int get hashCode => Object.hashAll([
        id,
        model,
        manufacturer,
        serialNumber,
        osVersion,
        mode,
        complianceState,
        enrollmentType,
        enrolledAt,
        enterpriseName,
        enrolledBy,
        ipAddress,
        connectionType,
        storageUsedBytes,
        storageTotalBytes,
        batteryPercent,
      ]);
}
