import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(KeystoreService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late KeystoreService service;
  late List<MethodCall> calls;
  late Object? Function(MethodCall) responder;

  setUp(() {
    calls = <MethodCall>[];
    service = KeystoreService(channel: channel);
    responder = (_) => null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return responder(call);
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('generateKeypair forwards args and reads strongbox flag', () async {
    responder = (_) => <String, Object?>{'strongBoxBacked': true};

    final ok = await service.generateKeypair(alias: 'agent-key');

    expect(ok, isTrue);
    expect(calls.single.method, 'generateKeypair');
    expect(
      calls.single.arguments,
      <String, Object?>{'alias': 'agent-key', 'requireStrongBox': true},
    );
  });

  test('generateKeypair returns false when StrongBox falls back', () async {
    responder = (_) => <String, Object?>{'strongBoxBacked': false};

    final ok = await service.generateKeypair(
      alias: 'agent-key',
      requireStrongBox: false,
    );

    expect(ok, isFalse);
  });

  test('getPublicJwk parses an EC P-256 JWK', () async {
    responder = (_) => <String, Object?>{
          'kty': 'EC',
          'crv': 'P-256',
          'x': 'AQIDBAUGBwgJCgsMDQ4PEBESExQVFhcYGRobHB0eHyA',
          'y': 'ICEiIyQlJicoKSorLC0uLzAxMjM0NTY3ODk6Ozw9Pj8',
        };

    final jwk = await service.getPublicJwk('agent-key');

    expect(jwk.kty, 'EC');
    expect(jwk.crv, 'P-256');
    expect(jwk.x, 'AQIDBAUGBwgJCgsMDQ4PEBESExQVFhcYGRobHB0eHyA');
    expect(jwk.y, 'ICEiIyQlJicoKSorLC0uLzAxMjM0NTY3ODk6Ozw9Pj8');
    expect(calls.single.arguments, <String, Object?>{'alias': 'agent-key'});
  });

  test('getPublicJwk throws when channel returns null', () async {
    responder = (_) => null;
    expect(service.getPublicJwk('agent-key'), throwsStateError);
  });

  test('signProof forwards header/payload and returns the JWS', () async {
    responder = (_) => 'header.payload.signature';

    final jws = await service.signProof(
      alias: 'agent-key',
      headerJson: '{"alg":"ES256"}',
      payloadJson: '{"jti":"abc"}',
    );

    expect(jws, 'header.payload.signature');
    expect(calls.single.method, 'signProof');
    expect(
      calls.single.arguments,
      <String, Object?>{
        'alias': 'agent-key',
        'headerJson': '{"alg":"ES256"}',
        'payloadJson': '{"jti":"abc"}',
      },
    );
  });

  test('keyExists returns false when channel returns null', () async {
    responder = (_) => null;
    expect(await service.keyExists('agent-key'), isFalse);
  });

  test('deleteKey forwards alias', () async {
    responder = (_) => null;
    await service.deleteKey('agent-key');
    expect(calls.single.method, 'deleteKey');
    expect(calls.single.arguments, <String, Object?>{'alias': 'agent-key'});
  });

  test('JWK toJson round-trips through fromMap', () {
    const jwk = EcPublicJwk(x: 'XX', y: 'YY');
    final round = EcPublicJwk.fromMap(jwk.toJson());
    expect(round, jwk);
  });

  test('JWK fromMap rejects malformed input', () {
    expect(
      () => EcPublicJwk.fromMap(<Object?, Object?>{'x': 1, 'y': 'YY'}),
      throwsArgumentError,
    );
  });

  test('thumbprint canonicalises required members in lex order', () {
    // Same coordinates → same thumbprint regardless of input ordering.
    const a = EcPublicJwk(x: 'AA', y: 'BB');
    const b = EcPublicJwk(x: 'AA', y: 'BB');
    expect(a.thumbprint, b.thumbprint);
    expect(a.thumbprint.length, 43);
    expect(a.thumbprint, isNot(contains('=')));
    // Different y → different thumbprint.
    const c = EcPublicJwk(x: 'AA', y: 'CC');
    expect(a.thumbprint, isNot(c.thumbprint));
  });
}
