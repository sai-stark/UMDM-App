import 'package:cdot_core/cdot_core.dart';
import 'package:test/test.dart';

void main() {
  group('User', () {
    test('initials handles single-word name', () {
      const u = User(id: '1', displayName: 'Asha', email: 'a@x.in');
      expect(u.initials, 'A');
    });

    test('initials handles multi-word name', () {
      const u = User(id: '1', displayName: 'Asha Kumar', email: 'a@x.in');
      expect(u.initials, 'AK');
    });

    test('initials handles extra whitespace', () {
      const u = User(id: '1', displayName: '  Asha   Kumar  ', email: 'a@x.in');
      expect(u.initials, 'AK');
    });
  });

  group('Device.maskedIpAddress', () {
    Device base() => Device(
          id: 'd1',
          model: 'Pixel 8',
          manufacturer: 'Google',
          serialNumber: 'SN1',
          osVersion: '15',
          mode: DeviceMode.agent,
          complianceState: ComplianceState.compliant,
          enrollmentType: EnrollmentType.qrCode,
          enrolledAt: DateTime(2026, 1, 1),
          enterpriseName: 'CDOT',
          enrolledBy: 'it@cdot.in',
        );

    test('returns null when no IP set', () {
      expect(base().maskedIpAddress, isNull);
    });

    test('masks last octet', () {
      final d = base().copyWith(ipAddress: '10.20.30.40');
      expect(d.maskedIpAddress, '10.20.30.***');
    });
  });

  group('ManagedApp state helpers', () {
    const app = ManagedApp(
      id: 'a1',
      packageName: 'in.cdot.timesheet',
      name: 'Timesheet',
      publisher: 'CDOT',
      state: ManagedAppState.required,
      iconUrl: 'about:blank',
    );

    test('isRequired', () {
      expect(app.isRequired, isTrue);
    });

    test('isInstalled is false for required', () {
      expect(app.isInstalled, isFalse);
    });
  });

  group('Failure', () {
    test('toString includes code', () {
      const f = NetworkFailure(message: 'offline');
      expect(f.toString(), contains('network'));
      expect(f.toString(), contains('offline'));
    });
  });
}
