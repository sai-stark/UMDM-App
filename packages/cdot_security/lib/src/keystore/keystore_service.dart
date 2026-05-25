import 'package:flutter/services.dart';

import 'jwk.dart';

/// Dart facade over the Android Keystore-backed DPoP service.
///
/// All operations are routed through the `in.cdot.security/keystore`
/// MethodChannel and execute on a dedicated background thread in Kotlin;
/// the returned Futures complete on the platform thread.
class KeystoreService {
  KeystoreService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.cdotb.umdm.security/keystore';

  final MethodChannel _channel;

  /// Whether StrongBox-backed keys are advertised by this device.
  Future<bool> strongBoxAvailable() async {
    final res = await _channel.invokeMethod<bool>('strongBoxAvailable');
    return res ?? false;
  }

  /// Generates an EC P-256 keypair under [alias] in the Android Keystore.
  ///
  /// Returns true if the key landed in StrongBox; false if the device lacks
  /// StrongBox and the key fell back to the TEE-backed provider.
  Future<bool> generateKeypair({
    required String alias,
    bool requireStrongBox = true,
  }) async {
    final res = await _channel.invokeMapMethod<String, Object?>(
      'generateKeypair',
      {'alias': alias, 'requireStrongBox': requireStrongBox},
    );
    return (res?['strongBoxBacked'] as bool?) ?? false;
  }

  Future<EcPublicJwk> getPublicJwk(String alias) async {
    final res = await _channel.invokeMapMethod<String, Object?>(
      'getPublicJwk',
      {'alias': alias},
    );
    if (res == null) {
      throw StateError('getPublicJwk returned null for alias "$alias"');
    }
    return EcPublicJwk.fromMap(res);
  }

  /// Signs a DPoP proof and returns the compact JWS
  /// (`base64url(header).base64url(payload).base64url(sig)`).
  ///
  /// [headerJson] and [payloadJson] are signed verbatim; the caller owns
  /// canonicalisation. The signature is ES256 with the JOSE-format raw R||S
  /// concatenation (RFC 7515 §3.4).
  Future<String> signProof({
    required String alias,
    required String headerJson,
    required String payloadJson,
  }) async {
    final res = await _channel.invokeMethod<String>('signProof', {
      'alias': alias,
      'headerJson': headerJson,
      'payloadJson': payloadJson,
    });
    if (res == null) {
      throw StateError('signProof returned null for alias "$alias"');
    }
    return res;
  }

  Future<bool> keyExists(String alias) async {
    final res = await _channel.invokeMethod<bool>(
      'keyExists',
      {'alias': alias},
    );
    return res ?? false;
  }

  Future<void> deleteKey(String alias) async {
    await _channel.invokeMethod<void>('deleteKey', {'alias': alias});
  }
}
