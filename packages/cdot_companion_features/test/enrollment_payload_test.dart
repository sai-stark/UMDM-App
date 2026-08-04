import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:flutter_test/flutter_test.dart';

/// The envelope the UEM enrollment endpoint returns for a work profile, with
/// the provisioning bundle a console renders into the QR code.
const String _envelopeJson = '''
{"qrCode":{"android.app.extra.PROVISIONING_ADMIN_EXTRAS_BUNDLE":{"com.google.android.apps.work.clouddpc.EXTRA_ENROLLMENT_TOKEN":"AOJVQSOVGWFTYPGYVDTO"},"android.app.extra.PROVISIONING_DEVICE_ADMIN_COMPONENT_NAME":"com.google.android.apps.work.clouddpc/.receivers.CloudDeviceAdminReceiver","android.app.extra.PROVISIONING_DEVICE_ADMIN_PACKAGE_DOWNLOAD_LOCATION":"https://play.google.com/managed/downloadManagingApp?identifier=setup","android.app.extra.PROVISIONING_DEVICE_ADMIN_SIGNATURE_CHECKSUM":"I5YvS0O5hXY46mb01BlRjq4oJJGs2kuUcHvVkAPEXlg","android.app.extra.PROVISIONING_WIFI_PASSWORD":"Nms@dev017","android.app.extra.PROVISIONING_WIFI_SECURITY_TYPE":"WPA","android.app.extra.PROVISIONING_WIFI_SSID":"MGKAP"},"enrollmentToken":"AOJVQSOVGWFTYPGYVDTO","enrollmentUrl":"https://enterprise.google.com/android/enroll?et=AOJVQSOVGWFTYPGYVDTO"}
''';

/// The same bundle printed straight into a QR, with no envelope around it.
const String _bareBundleJson = '''
{"android.app.extra.PROVISIONING_ADMIN_EXTRAS_BUNDLE":{"com.google.android.apps.work.clouddpc.EXTRA_ENROLLMENT_TOKEN":"AOJVQSOVGWFTYPGYVDTO"},"android.app.extra.PROVISIONING_DEVICE_ADMIN_COMPONENT_NAME":"com.google.android.apps.work.clouddpc/.receivers.CloudDeviceAdminReceiver"}
''';

void main() {
  group('EnrollmentPayload.tryParse', () {
    test('reads the token out of the UEM envelope', () {
      final EnrollmentPayload payload =
          EnrollmentPayload.tryParse(_envelopeJson)!;

      expect(payload.kind, EnrollmentPayloadKind.provisioningJson);
      expect(payload.token, 'AOJVQSOVGWFTYPGYVDTO');
      expect(
        payload.enrollmentUrl.toString(),
        'https://enterprise.google.com/android/enroll?et=AOJVQSOVGWFTYPGYVDTO',
      );
      expect(
        payload.adminComponent,
        'com.google.android.apps.work.clouddpc/.receivers.CloudDeviceAdminReceiver',
      );
      expect(payload.wifiSsid, 'MGKAP');
      expect(payload.supportsDirectProvisioning, isTrue);
    });

    test('forwards the provisioning extras untouched', () {
      final EnrollmentPayload payload =
          EnrollmentPayload.tryParse(_envelopeJson)!;

      // The native side hands these straight to the platform, so every key the
      // console sent has to survive parsing, including the nested bundle.
      expect(payload.provisioningExtras, hasLength(7));
      expect(
        payload.provisioningExtras[
            'android.app.extra.PROVISIONING_DEVICE_ADMIN_SIGNATURE_CHECKSUM'],
        'I5YvS0O5hXY46mb01BlRjq4oJJGs2kuUcHvVkAPEXlg',
      );
      expect(
        payload.provisioningExtras[
            'android.app.extra.PROVISIONING_ADMIN_EXTRAS_BUNDLE'],
        isA<Map<String, Object?>>().having(
          (m) =>
              m['com.google.android.apps.work.clouddpc.EXTRA_ENROLLMENT_TOKEN'],
          'token',
          'AOJVQSOVGWFTYPGYVDTO',
        ),
      );
    });

    test('accepts the bundle without the envelope and rebuilds the URL', () {
      final EnrollmentPayload payload =
          EnrollmentPayload.tryParse(_bareBundleJson)!;

      expect(payload.kind, EnrollmentPayloadKind.provisioningJson);
      expect(payload.token, 'AOJVQSOVGWFTYPGYVDTO');
      expect(
        payload.enrollmentUrl.toString(),
        'https://enterprise.google.com/android/enroll?et=AOJVQSOVGWFTYPGYVDTO',
      );
    });

    test('accepts a plain enrollment URL', () {
      final EnrollmentPayload payload = EnrollmentPayload.tryParse(
        ' https://enterprise.google.com/android/enroll?et=AOJVQSOVGWFTYPGYVDTO ',
      )!;

      expect(payload.kind, EnrollmentPayloadKind.enrollmentUrl);
      expect(payload.token, 'AOJVQSOVGWFTYPGYVDTO');
      // No bundle, so the browser handoff is the only route available.
      expect(payload.supportsDirectProvisioning, isFalse);
    });

    test('accepts a bare token and builds the enrollment URL for it', () {
      final EnrollmentPayload payload =
          EnrollmentPayload.tryParse('AOJVQSOVGWFTYPGYVDTO')!;

      expect(payload.kind, EnrollmentPayloadKind.token);
      expect(
        payload.enrollmentUrl.toString(),
        'https://enterprise.google.com/android/enroll?et=AOJVQSOVGWFTYPGYVDTO',
      );
    });

    test('rejects codes that are not enrollments', () {
      for (final String raw in <String>[
        '',
        '   ',
        'https://example.com/hello',
        'WIFI:S:MGKAP;T:WPA;P:secret;;',
        'not json {',
        '{"unrelated": true}',
        '{"android.app.extra.PROVISIONING_WIFI_SSID":"MGKAP"}',
        'short',
        'has spaces in it',
      ]) {
        expect(
          EnrollmentPayload.tryParse(raw),
          isNull,
          reason: 'should not be read as an enrollment: "$raw"',
        );
      }
    });
  });
}
