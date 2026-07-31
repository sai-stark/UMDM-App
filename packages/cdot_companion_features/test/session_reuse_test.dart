import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reports whatever the test asks it to, without touching the platform.
class _FakeConnectivity extends ConnectivityService {
  _FakeConnectivity({required this.online});

  final bool online;

  @override
  Future<bool> isOnline() async => online;
}

/// A response as Dio hands one back, for the refusal-classification tests.
Response<dynamic> _response({
  required int status,
  Object? body,
  Map<String, List<String>> headers = const {},
}) =>
    Response<dynamic>(
      requestOptions: RequestOptions(path: '/telemetry'),
      statusCode: status,
      data: body,
      headers: Headers.fromMap(headers),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final realConnectivity = ConnectivityService.instance;

  setUp(PayloadService.resetSession);

  tearDown(() {
    ConnectivityService.instance = realConnectivity;
    PayloadService.resetSession();
  });

  group('Session lifetime', () {
    test('a cold start holds nothing', () {
      expect(PayloadService.hasLiveSession, isFalse);
      expect(PayloadService.expiresAt, isNull);
      expect(PayloadService.sessionRemaining, isNull);
    });

    test('a token is live until its stated lifetime runs out', () {
      PayloadService.debugSetSession(
        accessToken: 'at',
        expiresInSec: 120,
      );

      expect(PayloadService.hasLiveSession, isTrue);
      // Retired ahead of the stated expiry, so it cannot lapse in the gap
      // between the check here and the server reading it.
      final left = PayloadService.sessionRemaining!;
      expect(left.inSeconds, lessThan(120));
      expect(left.inSeconds, greaterThan(100));
    });

    test('the guard never eats more than a quarter of a short lifetime', () {
      PayloadService.debugSetSession(accessToken: 'at', expiresInSec: 8);

      // A fixed 10s guard would have retired this token before it was issued.
      expect(PayloadService.hasLiveSession, isTrue);
      expect(PayloadService.sessionRemaining!.inSeconds, greaterThanOrEqualTo(5));
    });

    test('a lifetime the server never stated is not invented', () {
      PayloadService.debugSetSession(accessToken: 'at');

      // No expiry to count down to: the token is used until a 401 says
      // otherwise, which is more honest than guessing at a number.
      expect(PayloadService.hasLiveSession, isTrue);
      expect(PayloadService.expiresAt, isNull);
    });

    test('a lapsed token is not live', () {
      PayloadService.debugSetSession(
        accessToken: 'at',
        expiresInSec: 120,
        expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
      );

      expect(PayloadService.hasLiveSession, isFalse);
      expect(PayloadService.sessionRemaining, Duration.zero);
    });

    test('resetting drops the expiry with the token', () {
      PayloadService.debugSetSession(accessToken: 'at', expiresInSec: 120);
      PayloadService.resetSession();

      expect(PayloadService.hasLiveSession, isFalse);
      expect(PayloadService.expiresAt, isNull);
    });
  });

  group('ensureSession', () {
    test('reuses a live token instead of running a handoff', () async {
      // Offline is the proof: a handoff aborts immediately without a network
      // path, so a true here can only have come from the token already held.
      ConnectivityService.instance = _FakeConnectivity(online: false);
      PayloadService.debugSetSession(accessToken: 'at', expiresInSec: 120);

      expect(
        await PayloadService(AppConfig.defaults()).ensureSession(),
        isTrue,
      );
      expect(PayloadService.accessToken, 'at');
    });

    test('re-establishes once the token has lapsed', () async {
      ConnectivityService.instance = _FakeConnectivity(online: false);
      PayloadService.debugSetSession(
        accessToken: 'at',
        expiresInSec: 120,
        expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
      );

      // It tried — and offline, trying is all it can do. The point is that it
      // did not answer "yes" on the strength of an expired token.
      expect(
        await PayloadService(AppConfig.defaults()).ensureSession(),
        isFalse,
      );
    });

    test('forcing bypasses a live token', () async {
      ConnectivityService.instance = _FakeConnectivity(online: false);
      PayloadService.debugSetSession(accessToken: 'at', expiresInSec: 120);

      expect(
        await PayloadService(AppConfig.defaults()).ensureSession(force: true),
        isFalse,
      );
      // A failed attempt at a new session does not throw away the working one:
      // the server refusing us once is not a reason to stop being able to ask.
      expect(PayloadService.accessToken, 'at');
    });

    test('concurrent callers share one run', () async {
      ConnectivityService.instance = _FakeConnectivity(online: false);
      final service = PayloadService(AppConfig.defaults());

      final results = await Future.wait([
        service.ensureSession(),
        service.ensureSession(),
        service.ensureSession(),
      ]);

      expect(results, everyElement(isFalse));
    });
  });

  group('refusal classification', () {
    test('a nonce challenge is the proof failing, not the token', () {
      expect(
        PayloadService.isProofChallenge(
          _response(status: 401, body: {'error': 'use_dpop_nonce'}),
        ),
        isTrue,
      );
      expect(
        PayloadService.isProofChallenge(
          _response(
            status: 400,
            body: '',
            headers: {
              'www-authenticate': ['DPoP error="invalid_dpop_proof"'],
            },
          ),
        ),
        isTrue,
      );
    });

    test('a plain 401 is the token, and is worth a new session', () {
      expect(
        PayloadService.isProofChallenge(
          _response(status: 401, body: {'error': 'invalid_token'}),
        ),
        isFalse,
      );
    });
  });

  group('refresh endpoint', () {
    test('is absent by default, so an expired session re-runs the handoff', () {
      expect(AppConfig.defaults().agentRefreshUrl, isNull);
    });

    test('is resolved against the base url once an admin pushes a path', () {
      final config = AppConfig.fromMdmMap(const {
        'base_url': 'https://example.test/uemb',
        'agent_refresh_path': '/{platform}/devices/agent/refresh',
      });

      expect(
        config.agentRefreshUrl,
        'https://example.test/uemb/${AppConfig.platformSegment}/devices/agent/refresh',
      );
    });
  });
}
