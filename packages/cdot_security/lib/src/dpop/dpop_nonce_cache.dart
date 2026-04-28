/// Per-origin cache for the server-issued DPoP nonce (RFC 9449 §8).
///
/// One nonce is shared across every path under a given
/// `scheme://host[:port]` origin. Keep a single instance per app and pass it
/// into both the proof builder (read) and the Dio interceptor (write) so
/// updates seen on responses surface to subsequent outgoing proofs.
class DpopNonceCache {
  final Map<String, String> _byOrigin = <String, String>{};

  String? read(Uri uri) => _byOrigin[_originOf(uri)];

  void write(Uri uri, String nonce) {
    _byOrigin[_originOf(uri)] = nonce;
  }

  void clear() => _byOrigin.clear();

  static String _originOf(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    final isDefaultPort = (scheme == 'https' && uri.port == 443) ||
        (scheme == 'http' && uri.port == 80);
    final port = uri.hasPort && !isDefaultPort ? ':${uri.port}' : '';
    return '$scheme://${uri.host.toLowerCase()}$port';
  }
}
