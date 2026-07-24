// Manual runner: sign a REAL DPoP proof with the production [DpopProofBuilder]
// and POST it to the backend so the SERVER verifies it. Nothing is verified
// locally — the point is to see the backend accept (or reject) the proof.
//
//   flutter test test/live_handoff_check_test.dart
//
// Only the DPoP key is real here (a pure-Dart P-256 pair standing in for the
// hardware key, behind the same MethodChannel). Everything device-specific —
// agentId, nonce, integrity token — is dummy, which is fine: the backend's
// DPoP check is over the proof + JWK, independent of those fields.
//
// Edit [_baseUrl] if your backend is elsewhere.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/export.dart';

// ── Target ─────────────────────────────────────────────────────────────────
const _baseUrl = 'https://cmdm.cdot.in/uemb';
const _platform = 'android';
const _handoffPath = '/$_platform/devices/agent/handoff';
// The proof's htu is pinned to the token endpoint (server validates every
// proof against it, regardless of the request) — AppConstants.defaultDpopHtu.
const _htu = DpopProofBuilder.defaultHtu;

// Dummy device-side values.
const _agentId = 'agent-26cca949651c2610';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(KeystoreService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final domain = ECCurve_secp256r1();

  test('backend verifies a live DPoP handoff proof', () async {
    // ── Real P-256 key behind the keystore channel ─────────────────────────
    final rnd = _seededRandom();
    final gen = ECKeyGenerator()
      ..init(ParametersWithRandom(ECKeyGeneratorParameters(domain), rnd));
    final pair = gen.generateKeyPair();
    final priv = pair.privateKey as ECPrivateKey;
    final pub = pair.publicKey as ECPublicKey;
    final jwkX = _b64url(_i2osp(pub.Q!.x!.toBigInteger()!, 32));
    final jwkY = _b64url(_i2osp(pub.Q!.y!.toBigInteger()!, 32));

    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getPublicJwk':
          return {'kty': 'EC', 'crv': 'P-256', 'x': jwkX, 'y': jwkY};
        case 'signProof':
          final args = call.arguments as Map<Object?, Object?>;
          final input =
              '${_b64url(utf8.encode(args['headerJson']! as String))}'
              '.${_b64url(utf8.encode(args['payloadJson']! as String))}';
          final signer = ECDSASigner(SHA256Digest())
            ..init(true,
                ParametersWithRandom(PrivateKeyParameter(priv), _seededRandom()));
          final ecSig = signer.generateSignature(
              Uint8List.fromList(ascii.encode(input))) as ECSignature;
          final sig = Uint8List.fromList(_i2osp(ecSig.r, 32) + _i2osp(ecSig.s, 32));
          return '$input.${_b64url(sig)}';
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final keystore = KeystoreService(channel: channel);
    final jwk = await keystore.getPublicJwk(AppConstants_dpopKeyAlias);
    final handoffUrl = '$_baseUrl$_handoffPath';

    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      validateStatus: (_) => true, // read the server's own words on a refusal
    ));

    // What is answering at this address?
    try {
      final health = await dio.get<dynamic>('$_baseUrl/health');
      print('[probe] GET /health → HTTP ${health.statusCode}  body=${jsonEncode(health.data)}');
    } catch (e) {
      print('[probe] GET /health failed: $e');
    }

    // Sync the clock the proof's iat is stamped with, like the app does.
    try {
      final probe = await dio.head<dynamic>(handoffUrl);
      final learned = ServerClock.instance
          .learnFrom(probe.headers.value('date'), source: handoffUrl);
      print('[clock] server Date=${probe.headers.value('date')}  learned=$learned  '
          '${ServerClock.instance}');
    } catch (e) {
      print('[clock] probe failed (signing against device clock): $e');
    }

    Future<String> signProof({String? nonce}) => DpopProofBuilder(
          keystore: keystore,
          keyAlias: AppConstants_dpopKeyAlias,
          htm: 'POST',
          htu: _htu,
        ).build(
          httpMethod: 'POST',
          uri: Uri.parse(handoffUrl),
          nonce: nonce,
        );

    Map<String, Object> bodyWith(String proof) => {
          'agentId': _agentId,
          'nonce': 'dummy-integrity-nonce',
          'integrityToken': 'debug_attestation_placeholder',
          'dpopPublicKeyJwk': jwk.toJson(),
          'dpopProof': proof,
        };

    print('\n[handoff] → POST $handoffUrl');
    print('[handoff]   jwk.thumbprint = ${jwk.thumbprint}');

    var proof = await signProof();
    print('[handoff]   request body = ${jsonEncode(bodyWith(proof))}');
    var res = await dio.post<dynamic>(handoffUrl, data: bodyWith(proof));
    _logResponse('attempt 1', res);

    // One retry: the server just told us its nonce + clock — re-sign with both.
    final challenge = _proofChallenge(res);
    if (challenge != null) {
      final nonce = res.headers.value('DPoP-Nonce');
      ServerClock.instance
          .learnFrom(res.headers.value('date'), source: handoffUrl);
      print('[handoff] ⚠ proof challenged: $challenge  DPoP-Nonce=$nonce');
      proof = await signProof(nonce: nonce);
      res = await dio.post<dynamic>(handoffUrl, data: bodyWith(proof));
      _logResponse('attempt 2 (with nonce)', res);
    }

    final ok = res.statusCode == 200 || res.statusCode == 201;
    print('\n[handoff] ${ok ? '✅ backend ACCEPTED the DPoP proof' : '❌ backend did NOT accept — HTTP ${res.statusCode}'}\n');
    // Informational runner: it reports what the backend said rather than
    // asserting, so a rejection prints the reason instead of a bare failure.
    expect(res.statusCode, isNotNull,
        reason: 'no HTTP response — is the backend reachable at $_baseUrl?');
  }, timeout: const Timeout(Duration(seconds: 60)));
}

const AppConstants_dpopKeyAlias = 'cdot_dpop_key_2026';

void _logResponse(String label, Response<dynamic> res) {
  print('[handoff] ← [$label] HTTP ${res.statusCode} ${res.statusMessage ?? ''}');
  res.headers.forEach((k, v) => print('[handoff]     $k: ${v.join(', ')}'));
  print('[handoff]   body(${res.data.runtimeType})=${jsonEncode(res.data)}');
}

String? _proofChallenge(Response<dynamic> res) {
  final code = res.statusCode ?? 0;
  if (code != 400 && code != 401) return null;
  final auth = res.headers.value('www-authenticate') ?? '';
  final body = res.data;
  final text = '$auth ${body is String ? body : jsonEncode(body)}'.toLowerCase();
  for (final r in const ['use_dpop_nonce', 'invalid_dpop_proof']) {
    if (text.contains(r)) return '$r (HTTP $code)';
  }
  return null;
}

FortunaRandom _seededRandom() => FortunaRandom()
  ..seed(KeyParameter(Uint8List.fromList(
    List<int>.generate(32, (_) => Random.secure().nextInt(256)),
  )));

String _b64url(List<int> b) => base64Url.encode(b).replaceAll('=', '');

Uint8List _i2osp(BigInt n, int len) {
  final out = Uint8List(len);
  var v = n;
  for (var i = len - 1; i >= 0; i--) {
    out[i] = (v & BigInt.from(0xff)).toInt();
    v = v >> 8;
  }
  return out;
}
