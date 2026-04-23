import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sample data for the home dashboard. In production this is hydrated from
/// the AMAPI/policy stream.
final mockCurrentUserProvider = Provider<User>((ref) {
  return const User(
    id: 'u_1',
    displayName: 'Asha Kumar',
    email: 'asha.kumar@cdot.in',
    department: 'Field Operations',
  );
});

final mockCurrentDeviceProvider = FutureProvider<Device>((ref) async {
  await Future<void>.delayed(const Duration(milliseconds: 400));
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
});
