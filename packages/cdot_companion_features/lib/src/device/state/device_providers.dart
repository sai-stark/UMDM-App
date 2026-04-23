import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
