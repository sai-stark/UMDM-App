import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../device/services/device_service.dart';
import '../../device/services/battery_service.dart';

/// Sample data for the home dashboard. In production this is hydrated from
/// the AMAPI/policy stream.
final mockCurrentUserProvider = Provider<User>((ref) {
  return const User(
    id: 'u_1',
    displayName: 'Tony Stark',
    email: 'tony.stark@cdot.in',
    department: 'Stark Industries',
  );
});

final mockCurrentDeviceProvider = FutureProvider<Device>((ref) async {
  try {
    final deviceService = DeviceService();
    final batteryService = BatteryService();
    
    final snapshot = await deviceService.collect(collectSerial: true);
    final battery = await batteryService.collect();
    
    final total = snapshot.storageInfo.totalBytes ?? (128 * 1024 * 1024 * 1024);
    final available = snapshot.storageInfo.availableBytes ?? (44 * 1024 * 1024 * 1024);
    final used = total - available;

    return Device(
      id: 'd_1',
      model: snapshot.deviceInfo.model ?? 'Pixel 8',
      manufacturer: snapshot.deviceInfo.manufacturer ?? 'Google',
      serialNumber: snapshot.deviceInfo.serialNumber ?? '2G08Y0CDOT214',
      osVersion: 'Android ${snapshot.osInfo.version ?? "15"}',
      mode: DeviceMode.agent,
      complianceState: ComplianceState.compliant,
      enrollmentType: EnrollmentType.sso,
      enrolledAt: DateTime(2026, 2, 14),
      enterpriseName: 'C-DOT',
      enrolledBy: 'it-desk@cdot.in',
      ipAddress: '10.24.118.87',
      connectionType: 'Wi-Fi · CDOT-Secure',
      storageUsedBytes: used,
      storageTotalBytes: total,
      batteryPercent: battery.level ?? 73,
    );
  } catch (_) {
    // Fallback on unsupported platforms or when platform channels are not registered yet
    return Device(
      id: 'd_1',
      model: 'Pixel 8',
      manufacturer: 'Google',
      serialNumber: '2G08Y0CDOT214',
      osVersion: 'Android 15',
      mode: DeviceMode.agent,
      complianceState: ComplianceState.compliant,
      enrollmentType: EnrollmentType.sso,
      enrolledAt: DateTime(2026, 2, 14),
      enterpriseName: 'C-DOT',
      enrolledBy: 'it-desk@cdot.in',
      ipAddress: '10.24.118.87',
      connectionType: 'Wi-Fi · CDOT-Secure',
      storageUsedBytes: 84 * 1024 * 1024 * 1024,
      storageTotalBytes: 128 * 1024 * 1024 * 1024,
      batteryPercent: 73,
    );
  }
});
