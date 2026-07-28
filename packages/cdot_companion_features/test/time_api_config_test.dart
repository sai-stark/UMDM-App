import 'package:cdot_companion_features/src/device/config/app_config.dart';
import 'package:cdot_companion_features/src/device/config/constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// The keys an EMM would push, on top of the one required base URL.
AppConfig _fromMdm(Map<String, dynamic> overrides) => AppConfig.fromMdmMap({
      'base_url': 'https://cmdm.cdot.in/uemb',
      ...overrides,
    });

void main() {
  group('time endpoint resolution', () {
    test('derives from base_url and the default path when nothing is pushed',
        () {
      final config = _fromMdm(const {});

      expect(config.timeApiPath, AppConstants.keycloakTimePath);
      expect(config.timeApiUrlOverride, isNull);
      expect(
        config.timeApiUrl,
        'https://cmdm.cdot.in/uemb/api/admin/keycloak/time',
      );
    });

    test('honours a pushed path', () {
      final config = _fromMdm(const {'time_api_path': '/v2/clock'});

      expect(config.timeApiUrl, 'https://cmdm.cdot.in/uemb/v2/clock');
    });

    test('a full URL override wins over base_url and the path', () {
      final config = _fromMdm(const {
        'time_api_path': '/api/admin/keycloak/time',
        'time_api_url': 'https://cmdm.cdot.in/haami/realms/uem/time',
      });

      expect(config.timeApiUrl, 'https://cmdm.cdot.in/haami/realms/uem/time');
    });

    test('an override wins even when the path has been cleared', () {
      final config = _fromMdm(const {
        'time_api_path': '',
        'time_api_url': 'https://clock.example.gov.in/now',
      });

      expect(config.timeApiUrl, 'https://clock.example.gov.in/now');
    });

    test('clearing both disables the endpoint entirely', () {
      final config = _fromMdm(const {'time_api_path': '', 'time_api_url': ''});

      expect(config.timeApiUrl, isNull);
    });

    test('a malformed override is ignored, leaving the path in charge', () {
      for (final bad in const [
        'not a url',
        '/api/admin/keycloak/time', // relative — that is what the path key is for
        'ftp://cmdm.cdot.in/time',
        'https://', // no authority
      ]) {
        final config = _fromMdm({'time_api_url': bad});

        expect(config.timeApiUrlOverride, isNull, reason: 'rejected: $bad');
        expect(
          config.timeApiUrl,
          'https://cmdm.cdot.in/uemb/api/admin/keycloak/time',
          reason: 'falls back for: $bad',
        );
      }
    });

    test('a trailing slash on the override is trimmed', () {
      final config =
          _fromMdm(const {'time_api_url': 'https://clock.example.gov.in/now/'});

      expect(config.timeApiUrl, 'https://clock.example.gov.in/now');
    });
  });

  group('time endpoint timeout', () {
    test('falls back to the general HTTP timeout when unset', () {
      final config = _fromMdm(const {'http_timeout_sec': 20});

      expect(config.timeApiTimeoutSec, isNull);
      expect(config.timeApiTimeout, const Duration(seconds: 20));
    });

    test('a pushed zero means "use the general timeout", not "clamp to min"',
        () {
      // An EMM console cannot leave an integer blank, so zero is how the
      // declared default arrives.
      final config =
          _fromMdm(const {'http_timeout_sec': 20, 'time_api_timeout_sec': 0});

      expect(config.timeApiTimeoutSec, isNull);
      expect(config.timeApiTimeout, const Duration(seconds: 20));
    });

    test('a pushed value overrides the general timeout, clamped', () {
      expect(
        _fromMdm(const {'http_timeout_sec': 20, 'time_api_timeout_sec': 8})
            .timeApiTimeout,
        const Duration(seconds: 8),
      );
      expect(
        _fromMdm(const {'time_api_timeout_sec': 999}).timeApiTimeout,
        Duration(seconds: AppConstants.maxHttpTimeoutSec),
      );
      expect(
        _fromMdm(const {'time_api_timeout_sec': 1}).timeApiTimeout,
        Duration(seconds: AppConstants.minHttpTimeoutSec),
      );
    });
  });

  test('the debug screen shows both the override and what it resolved to', () {
    final entries = Map.fromEntries(
      _fromMdm(const {'time_api_url': 'https://clock.example.gov.in/now'})
          .toDebugEntries(),
    );

    expect(entries['time_api_url (override)'], 'https://clock.example.gov.in/now');
    expect(entries['time_api_url (effective)'], 'https://clock.example.gov.in/now');
    expect(entries['time_api_timeout_sec'], contains('from http_timeout_sec'));
  });
}
