import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../keystore/jwk.dart';
import '../keystore/keystore_service.dart';
import 'server_clock.dart';

/// Receives every proof this package signs, for logging. [header] and
/// [payload] are the exact maps that were serialized and signed; [jws] is the
/// compact serialization handed to the caller.
///
/// This package logs nothing itself — pass a sink to see the claims.
typedef DpopProofSink = void Function({
  required Map<String, Object> header,
  required Map<String, Object> payload,
  required String jws,
});

/// Mints DPoP proof JWTs (RFC 9449 §4) signed by a Keystore-backed ES256 key.
///
/// One instance per logical agent identity. The public JWK is fetched lazily
/// on first build and reused. The signature itself is performed by the
/// hardware-backed [KeystoreService].
class DpopProofBuilder {
  /// Fallback pin for `htu` when no [htu] override is supplied and the server
  /// still validates every proof against the token endpoint regardless of the
  /// request it accompanies.
  static const String defaultHtu =
      'https://cmdm.cdot.in/haami/realms/uem/protocol/openid-connect/token';

  /// [htm]/[htu], when non-null, pin those claims instead of deriving them
  /// from the request being signed — the server currently validates every
  /// proof against the token endpoint. Pass null for either to fall back to
  /// the real request method / canonicalized request URI.
  ///
  /// [incrementIat] and [decrementIat] shift the `iat` claim by whole seconds
  /// (net offset = `incrementIat - decrementIat`), to compensate for clock
  /// skew between the device and the server.
  DpopProofBuilder({
    required KeystoreService keystore,
    required String keyAlias,
    String? htm = 'POST',
    String? htu = defaultHtu,
    int incrementIat = 0,
    int decrementIat = 0,
    DpopProofSink? onProofSigned,
    Random? secureRandom,
    DateTime Function()? clock,
  })  : _keystore = keystore,
        _keyAlias = keyAlias,
        _htm = htm,
        _htu = htu,
        _incrementIat = incrementIat,
        _decrementIat = decrementIat,
        _onProofSigned = onProofSigned,
        _secureRandom = secureRandom ?? Random.secure(),
        _clock = clock ?? ServerClock.instance.now;

  final KeystoreService _keystore;
  final String _keyAlias;
  final String? _htm;
  final String? _htu;
  final int _incrementIat;
  final int _decrementIat;
  final DpopProofSink? _onProofSigned;
  final Random _secureRandom;
  final DateTime Function() _clock;

  EcPublicJwk? _publicJwk;

  /// Builds and signs a DPoP proof for a single HTTP request.
  ///
  /// When [accessToken] is provided the `ath` claim is included, as required
  /// by RFC 9449 §4.3 whenever a DPoP-bound access token is also being sent.
  /// When [nonce] is provided it is set as the `nonce` claim (RFC 9449 §8).
  ///
  /// [httpMethod] and [uri] are used only for the claims the constructor did
  /// not pin — see the `htm`/`htu` constructor arguments.
  Future<String> build({
    required String httpMethod,
    required Uri uri,
    String? accessToken,
    String? nonce,
  }) async {
    final jwk = _publicJwk ??= await _keystore.getPublicJwk(_keyAlias);

    final header = <String, Object>{
      'typ': 'dpop+jwt',
      'alg': 'ES256',
      'jwk': jwk.toJson(),
    };

    final payload = <String, Object>{
      'jti': _generateJti(),
      'htm': _htm ?? httpMethod.toUpperCase(),
      'htu': _htu ?? _canonicalHtu(uri),
      'iat': _clock().toUtc().millisecondsSinceEpoch ~/ 1000 +
          _incrementIat -
          _decrementIat,
    };
    if (accessToken != null) {
      payload['ath'] = _ath(accessToken);
    }
    if (nonce != null) {
      payload['nonce'] = nonce;
    }

    final jws = await _keystore.signProof(
      alias: _keyAlias,
      headerJson: jsonEncode(header),
      payloadJson: jsonEncode(payload),
    );
    _onProofSigned?.call(header: header, payload: payload, jws: jws);
    return jws;
  }

  String _generateJti() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    return _base64UrlNoPad(bytes);
  }

  String _ath(String accessToken) =>
      _base64UrlNoPad(sha256.convert(utf8.encode(accessToken)).bytes);

  static String _base64UrlNoPad(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  /// Used when no `htu` override is pinned.
  static String _canonicalHtu(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    final isDefaultPort = (scheme == 'https' && uri.port == 443) ||
        (scheme == 'http' && uri.port == 80);
    return Uri(
      scheme: scheme,
      host: uri.host.toLowerCase(),
      port: uri.hasPort && !isDefaultPort ? uri.port : null,
      path: uri.path.isEmpty ? '/' : uri.path,
    ).toString();
  }
}
