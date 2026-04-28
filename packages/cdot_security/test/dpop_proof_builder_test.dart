import 'dart:convert';
import 'dart:math';

import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(KeystoreService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late KeystoreService keystore;
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    keystore = KeystoreService(channel: channel);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getPublicJwk':
          return <String, Object?>{
            'kty': 'EC',
            'crv': 'P-256',
            'x': 'XX',
            'y': 'YY',
          };
        case 'signProof':
          return 'header.payload.sig';
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  Map<String, Object?> headerOf(MethodCall c) {
    final args = c.arguments as Map<Object?, Object?>;
    return jsonDecode(args['headerJson']! as String) as Map<String, Object?>;
  }

  Map<String, Object?> payloadOf(MethodCall c) {
    final args = c.arguments as Map<Object?, Object?>;
    return jsonDecode(args['payloadJson']! as String) as Map<String, Object?>;
  }

  test('produces a header with typ/alg/jwk and a payload with jti/htm/htu/iat',
      () async {
    final builder = DpopProofBuilder(
      keystore: keystore,
      keyAlias: 'agent',
      secureRandom: Random(42),
      clock: () => DateTime.fromMillisecondsSinceEpoch(1700000000000),
    );

    final jws = await builder.build(
      httpMethod: 'POST',
      uri: Uri.parse('https://api.example.com/foo?ignored=1'),
    );

    expect(jws, 'header.payload.sig');
    final signCall = calls.firstWhere((c) => c.method == 'signProof');

    final header = headerOf(signCall);
    expect(header['typ'], 'dpop+jwt');
    expect(header['alg'], 'ES256');
    expect(header['jwk'], <String, String>{
      'kty': 'EC',
      'crv': 'P-256',
      'x': 'XX',
      'y': 'YY',
    });

    final payload = payloadOf(signCall);
    expect(payload['htm'], 'POST');
    expect(payload['htu'], 'https://api.example.com/foo');
    expect(payload['iat'], 1700000000);
    expect(payload['jti'], isA<String>());
    expect((payload['jti']! as String).length, greaterThanOrEqualTo(20));
    expect(payload.containsKey('ath'), isFalse);
    expect(payload.containsKey('nonce'), isFalse);
  });

  test('lowercases the HTTP method case', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(
      httpMethod: 'get',
      uri: Uri.parse('https://a.com/'),
    );
    final signCall = calls.firstWhere((c) => c.method == 'signProof');
    expect(payloadOf(signCall)['htm'], 'GET');
  });

  test('canonicalizes htu — strips query/fragment, lowercases host/scheme, '
      'drops default port, defaults empty path to /', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(
      httpMethod: 'POST',
      uri: Uri.parse('HTTPS://API.Example.COM:443/v1/handoff?x=1#frag'),
    );
    final signCall = calls.firstWhere((c) => c.method == 'signProof');
    expect(payloadOf(signCall)['htu'], 'https://api.example.com/v1/handoff');
  });

  test('preserves non-default port in htu', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(
      httpMethod: 'GET',
      uri: Uri.parse('https://api.example.com:8443/x'),
    );
    final signCall = calls.firstWhere((c) => c.method == 'signProof');
    expect(payloadOf(signCall)['htu'], 'https://api.example.com:8443/x');
  });

  test('includes ath claim when access token is provided', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(
      httpMethod: 'GET',
      uri: Uri.parse('https://a.com/'),
      accessToken: 'tok',
    );
    final payload = payloadOf(calls.firstWhere((c) => c.method == 'signProof'));
    expect(payload['ath'], isA<String>());
    final ath = payload['ath']! as String;
    expect(ath.contains('='), isFalse);
    expect(ath.contains('+'), isFalse);
    expect(ath.contains('/'), isFalse);
    // sha256("tok") in base64url no-pad
    expect(ath, 'GnZ0607njffhrEOak8P6jjyUV4TU3sn9jjARc4svHWI');
  });

  test('includes nonce claim when provided', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(
      httpMethod: 'GET',
      uri: Uri.parse('https://a.com/'),
      nonce: 'srv-nonce-1',
    );
    expect(
      payloadOf(calls.firstWhere((c) => c.method == 'signProof'))['nonce'],
      'srv-nonce-1',
    );
  });

  test('caches the public JWK after the first fetch', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(httpMethod: 'GET', uri: Uri.parse('https://a.com/'));
    await builder.build(httpMethod: 'GET', uri: Uri.parse('https://a.com/'));
    final jwkCalls = calls.where((c) => c.method == 'getPublicJwk').toList();
    expect(jwkCalls.length, 1);
  });

  test('emits a fresh jti per build', () async {
    final builder = DpopProofBuilder(keystore: keystore, keyAlias: 'agent');
    await builder.build(httpMethod: 'GET', uri: Uri.parse('https://a.com/'));
    await builder.build(httpMethod: 'GET', uri: Uri.parse('https://a.com/'));
    final signs = calls.where((c) => c.method == 'signProof').toList();
    final j1 = payloadOf(signs[0])['jti'];
    final j2 = payloadOf(signs[1])['jti'];
    expect(j1, isNot(equals(j2)));
  });
}
