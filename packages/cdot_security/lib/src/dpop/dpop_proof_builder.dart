import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../keystore/jwk.dart';
import '../keystore/keystore_service.dart';

/// Mints DPoP proof JWTs (RFC 9449 §4) signed by a Keystore-backed ES256 key.
///
/// One instance per logical agent identity. The public JWK is fetched lazily
/// on first build and reused. The signature itself is performed by the
/// hardware-backed [KeystoreService].
class DpopProofBuilder {
  DpopProofBuilder({
    required KeystoreService keystore,
    required String keyAlias,
    Random? secureRandom,
    DateTime Function()? clock,
  })  : _keystore = keystore,
        _keyAlias = keyAlias,
        _secureRandom = secureRandom ?? Random.secure(),
        _clock = clock ?? DateTime.now;

  final KeystoreService _keystore;
  final String _keyAlias;
  final Random _secureRandom;
  final DateTime Function() _clock;

  EcPublicJwk? _publicJwk;

  /// Builds and signs a DPoP proof for a single HTTP request.
  ///
  /// When [accessToken] is provided the `ath` claim is included, as required
  /// by RFC 9449 §4.3 whenever a DPoP-bound access token is also being sent.
  /// When [nonce] is provided it is set as the `nonce` claim (RFC 9449 §8).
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
      'htm': httpMethod.toUpperCase(),
      'htu': _canonicalHtu(uri),
      'iat': _clock().toUtc().millisecondsSinceEpoch ~/ 1000,
    };
    if (accessToken != null) {
      payload['ath'] = _ath(accessToken);
    }
    if (nonce != null) {
      payload['nonce'] = nonce;
    }

    return _keystore.signProof(
      alias: _keyAlias,
      headerJson: jsonEncode(header),
      payloadJson: jsonEncode(payload),
    );
  }

  String _generateJti() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    return _base64UrlNoPad(bytes);
  }

  String _ath(String accessToken) =>
      _base64UrlNoPad(sha256.convert(utf8.encode(accessToken)).bytes);

  static String _base64UrlNoPad(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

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
