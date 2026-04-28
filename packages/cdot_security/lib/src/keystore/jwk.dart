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
