import 'dart:async';

import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubProofBuilder extends DpopProofBuilder {
  _StubProofBuilder(this._record)
      : super(
          keystore: KeystoreService(channel: const MethodChannel('unused')),
          keyAlias: 'unused',
        );

  final List<Map<String, Object?>> _record;

  @override
  Future<String> build({
    required String httpMethod,
    required Uri uri,
    String? accessToken,
    String? nonce,
  }) async {
    _record.add(<String, Object?>{
      'httpMethod': httpMethod,
      'uri': uri.toString(),
      'accessToken': accessToken,
      'nonce': nonce,
    });
    return 'proof-${_record.length}';
  }
}

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this._script);

  final List<ResponseBody Function(RequestOptions)> _script;
  final List<RequestOptions> seen = <RequestOptions>[];
  int _i = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<dynamic>? cancelFuture,
  ) async {
    seen.add(options);
    if (_i >= _script.length) {
      throw StateError('No scripted response for call ${_i + 1}');
    }
    final responder = _script[_i++];
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _resp({
  int statusCode = 200,
  String body = '{}',
  Map<String, List<String>> headers = const <String, List<String>>{},
}) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json'],
      ...headers,
    },
  );
}

void main() {
  late List<Map<String, Object?>> proofCalls;
  late DpopNonceCache cache;
  late Dio dio;
  late _ScriptedAdapter adapter;
  late String? token;

  void wireDio(
    List<ResponseBody Function(RequestOptions)> script, {
    DpopRetryHook? onProofRejected,
  }) {
    proofCalls = <Map<String, Object?>>[];
    cache = DpopNonceCache();
    adapter = _ScriptedAdapter(script);
    final created = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = adapter;
    created.interceptors.add(
      DpopInterceptor(
        dio: created,
        proofBuilder: _StubProofBuilder(proofCalls),
        nonceCache: cache,
        accessTokenProvider: () async => token,
        onProofRejected: onProofRejected,
      ),
    );
    dio = created;
  }

  setUp(() {
    token = null;
  });

  test('attaches DPoP header without Authorization when no token', () async {
    wireDio(<ResponseBody Function(RequestOptions)>[(_) => _resp()]);

    await dio.get<dynamic>('/handoff');

    expect(adapter.seen.single.headers['DPoP'], 'proof-1');
    expect(adapter.seen.single.headers.containsKey('Authorization'), isFalse);
    expect(proofCalls.single['accessToken'], isNull);
    expect(proofCalls.single['nonce'], isNull);
    expect(proofCalls.single['httpMethod'], 'GET');
  });

  test('attaches DPoP-scheme Authorization when access token is present',
      () async {
    token = 'abc-token';
    wireDio(<ResponseBody Function(RequestOptions)>[(_) => _resp()]);

    await dio.post<dynamic>('/telemetry');

    expect(adapter.seen.single.headers['DPoP'], 'proof-1');
    expect(adapter.seen.single.headers['Authorization'], 'DPoP abc-token');
    expect(proofCalls.single['accessToken'], 'abc-token');
  });

  test('captures DPoP-Nonce on successful response and uses it on next request',
      () async {
    wireDio(<ResponseBody Function(RequestOptions)>[
      (_) => _resp(
            headers: <String, List<String>>{
              'dpop-nonce': <String>['srv-1'],
            },
          ),
      (_) => _resp(),
    ]);

    await dio.get<dynamic>('/a');
    expect(proofCalls[0]['nonce'], isNull);

    await dio.get<dynamic>('/b');
    expect(proofCalls[1]['nonce'], 'srv-1');
  });

  test('on 401 use_dpop_nonce, retries once with new nonce and resolves',
      () async {
    wireDio(<ResponseBody Function(RequestOptions)>[
      (_) => _resp(
            statusCode: 401,
            body: '',
            headers: <String, List<String>>{
              'www-authenticate': <String>['DPoP error="use_dpop_nonce"'],
              'dpop-nonce': <String>['fresh-nonce'],
            },
          ),
      (_) => _resp(),
    ]);

    final response = await dio.post<dynamic>('/handoff');

    expect(response.statusCode, 200);
    expect(adapter.seen.length, 2);
    expect(proofCalls.length, 2);
    expect(proofCalls[0]['nonce'], isNull);
    expect(proofCalls[1]['nonce'], 'fresh-nonce');
    expect(adapter.seen[1].headers['DPoP'], 'proof-2');
  });

  test('on 400 use_dpop_nonce body (token endpoint), retries once', () async {
    wireDio(<ResponseBody Function(RequestOptions)>[
      (_) => _resp(
            statusCode: 400,
            body: '{"error":"use_dpop_nonce"}',
            headers: <String, List<String>>{
              'dpop-nonce': <String>['token-nonce'],
            },
          ),
      (_) => _resp(),
    ]);

    final response = await dio.post<dynamic>('/token');

    expect(response.statusCode, 200);
    expect(proofCalls[1]['nonce'], 'token-nonce');
  });

  test('does not loop — second use_dpop_nonce surfaces as error', () async {
    wireDio(<ResponseBody Function(RequestOptions)>[
      (_) => _resp(
            statusCode: 401,
            body: '',
            headers: <String, List<String>>{
              'www-authenticate': <String>['DPoP error="use_dpop_nonce"'],
              'dpop-nonce': <String>['n1'],
            },
          ),
      (_) => _resp(
            statusCode: 401,
            body: '',
            headers: <String, List<String>>{
              'www-authenticate': <String>['DPoP error="use_dpop_nonce"'],
              'dpop-nonce': <String>['n2'],
            },
          ),
    ]);

    await expectLater(
      dio.get<dynamic>('/x'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'statusCode',
          401,
        ),
      ),
    );
    expect(adapter.seen.length, 2);
  });

  test('non-DPoP 401 is not retried', () async {
    wireDio(<ResponseBody Function(RequestOptions)>[
      (_) => _resp(
            statusCode: 401,
            body: '',
            headers: <String, List<String>>{
              'www-authenticate': <String>['Bearer realm="api"'],
            },
          ),
    ]);

    await expectLater(dio.get<dynamic>('/x'), throwsA(isA<DioException>()));
    expect(adapter.seen.length, 1);
  });

  test('runs onProofRejected before re-signing a rejected proof', () async {
    final order = <String>[];
    wireDio(
      <ResponseBody Function(RequestOptions)>[
        (_) {
          order.add('request-1');
          return _resp(
            statusCode: 400,
            body: '{"error":"invalid_dpop_proof"}',
          );
        },
        (_) {
          order.add('request-2');
          return _resp();
        },
      ],
      onProofRejected: (response) async {
        order.add('hook(${response.statusCode})');
      },
    );

    final response = await dio.post<dynamic>('/handoff');

    expect(response.statusCode, 200);
    // The hook has to land between the rejection and the proof that replaces
    // it — a clock corrected after the re-sign would correct nothing.
    expect(order, <String>['request-1', 'hook(400)', 'request-2']);
    expect(proofCalls.length, 2);
  });

  test('a throwing onProofRejected does not swallow the retry', () async {
    wireDio(
      <ResponseBody Function(RequestOptions)>[
        (_) => _resp(statusCode: 400, body: '{"error":"invalid_dpop_proof"}'),
        (_) => _resp(),
      ],
      onProofRejected: (_) async => throw StateError('time endpoint is down'),
    );

    final response = await dio.post<dynamic>('/handoff');

    expect(response.statusCode, 200);
    expect(adapter.seen.length, 2);
  });

  test('onProofRejected does not run when the response is not retried',
      () async {
    var calls = 0;
    wireDio(
      <ResponseBody Function(RequestOptions)>[
        (_) => _resp(
              statusCode: 401,
              body: '',
              headers: <String, List<String>>{
                'www-authenticate': <String>['Bearer realm="api"'],
              },
            ),
      ],
      onProofRejected: (_) async => calls++,
    );

    await expectLater(dio.get<dynamic>('/x'), throwsA(isA<DioException>()));
    expect(calls, 0);
  });

  test('use_dpop_nonce without nonce header is not retried', () async {
    wireDio(<ResponseBody Function(RequestOptions)>[
      (_) => _resp(
            statusCode: 401,
            body: '',
            headers: <String, List<String>>{
              'www-authenticate': <String>['DPoP error="use_dpop_nonce"'],
            },
          ),
    ]);

    await expectLater(dio.get<dynamic>('/x'), throwsA(isA<DioException>()));
    expect(adapter.seen.length, 1);
  });
}
