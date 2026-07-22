import 'dart:convert';

import 'package:crypto/crypto.dart';

/// EC P-256 public key in JSON Web Key form (RFC 7517 §4, RFC 7518 §6.2).
class EcPublicJwk {
  const EcPublicJwk({required this.x, required this.y});

  /// Base64url(no padding) of the unsigned big-endian 32-byte X coordinate.
  final String x;

  /// Base64url(no padding) of the unsigned big-endian 32-byte Y coordinate.
  final String y;

  String get kty => 'EC';
  String get crv => 'P-256';

  Map<String, String> toJson() => {
        'kty': kty,
        'crv': crv,
        'x': x,
        'y': y,
      };

  /// RFC 7638 §3 thumbprint: base64url(SHA-256(canonical JSON of required
  /// JWK members in lexicographic order, no whitespace)).
  ///
  /// For an EC key the required members are `crv`, `kty`, `x`, `y`.
  String get thumbprint =>
      base64Url.encode(_thumbprintDigest).replaceAll('=', '');

  /// The same digest as [thumbprint], lowercase hex instead of base64url.
  /// Some servers publish the key hash in this form.
  String get thumbprintHex => _thumbprintDigest
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  /// Whether [candidate] is this key's thumbprint, in either the base64url
  /// (RFC 7638) or hex encoding.
  ///
  /// Used to check that a server bound its tokens to *this* key and not to
  /// one substituted along the way.
  bool matchesThumbprint(String candidate) {
    final trimmed = candidate.trim();
    return trimmed == thumbprint ||
        trimmed.toLowerCase() == thumbprintHex;
  }

  List<int> get _thumbprintDigest {
    final canonical = '{"crv":"$crv","kty":"$kty","x":"$x","y":"$y"}';
    return sha256.convert(utf8.encode(canonical)).bytes;
  }

  factory EcPublicJwk.fromMap(Map<Object?, Object?> map) {
    final x = map['x'];
    final y = map['y'];
    if (x is! String || y is! String) {
      throw ArgumentError('Invalid EC JWK map: $map');
    }
    return EcPublicJwk(x: x, y: y);
  }

  @override
  bool operator ==(Object other) =>
      other is EcPublicJwk && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'EcPublicJwk(x: $x, y: $y)';
}
