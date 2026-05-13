import 'dart:convert';
import 'dart:io';

/// Lightweight helper for OIDC token operations against an Identity Provider
/// (Keycloak, Azure AD, etc.).
///
/// All methods accept a `discoveryUrl` and resolve endpoints dynamically
/// from the OIDC discovery document, so no hard-coded URLs are needed.
class OidcTokenService {
  const OidcTokenService._();

  // ── Discovery ──────────────────────────────────────────────────────────

  /// Fetches the OIDC discovery document and returns it as a map.
  static Future<Map<String, dynamic>?> _fetchDiscovery(
    String discoveryUrl,
  ) async {
    try {
      final client = HttpClient()
        ..badCertificateCallback = (_, __, ___) => true;
      final request = await client.getUrl(Uri.parse(discoveryUrl));
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      client.close();
      if (response.statusCode != 200) return null;
      return json.decode(body) as Map<String, dynamic>;
    } on Exception {
      return null;
    }
  }

  /// Resolves the `token_endpoint` from the OIDC discovery document.
  static Future<String?> resolveTokenEndpoint(String discoveryUrl) async {
    final doc = await _fetchDiscovery(discoveryUrl);
    return doc?['token_endpoint'] as String?;
  }

  /// Resolves the `userinfo_endpoint` from the OIDC discovery document.
  static Future<String?> resolveUserinfoEndpoint(String discoveryUrl) async {
    final doc = await _fetchDiscovery(discoveryUrl);
    return doc?['userinfo_endpoint'] as String?;
  }

  // ── Token Validation ───────────────────────────────────────────────────

  /// Validates an access token by calling the IdP's userinfo endpoint.
  ///
  /// Returns `true` if the token is still active (HTTP 200).
  /// Returns `false` on HTTP 401 / network error / any failure.
  static Future<bool> validateToken(
    String discoveryUrl,
    String accessToken,
  ) async {
    try {
      final userinfoUrl = await resolveUserinfoEndpoint(discoveryUrl);
      if (userinfoUrl == null) return false;

      final client = HttpClient()
        ..badCertificateCallback = (_, __, ___) => true;
      final request = await client.getUrl(Uri.parse(userinfoUrl));
      request.headers.set('Authorization', 'Bearer $accessToken');

      final response = await request.close();
      // Drain the response body.
      await response.drain<void>();
      client.close();

      return response.statusCode == 200;
    } on Exception {
      return false;
    }
  }

  // ── Token Refresh ──────────────────────────────────────────────────────

  /// Attempts to refresh tokens using a refresh token.
  ///
  /// Returns the full token response map on success, or `null` on failure
  /// (revoked session, expired refresh token, network error, etc.).
  static Future<Map<String, dynamic>?> refreshToken({
    required String discoveryUrl,
    required String clientId,
    required String refreshToken,
  }) async {
    try {
      final tokenUrl = await resolveTokenEndpoint(discoveryUrl);
      if (tokenUrl == null) return null;

      final client = HttpClient()
        ..badCertificateCallback = (_, __, ___) => true;
      final request = await client.postUrl(Uri.parse(tokenUrl));
      request.headers.set('Content-Type', 'application/x-www-form-urlencoded');

      final body = Uri(queryParameters: {
        'grant_type': 'refresh_token',
        'client_id': clientId,
        'refresh_token': refreshToken,
      }).query;
      request.write(body);

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      client.close();

      if (response.statusCode != 200) return null;
      return json.decode(responseBody) as Map<String, dynamic>;
    } on Exception {
      return null;
    }
  }

  // ── Resource Owner Password Credentials (ROPC) ─────────────────────────

  /// Authenticates with username/password using the ROPC grant.
  ///
  /// Returns the token response map on success.
  /// Throws an [OidcAuthException] on failure.
  static Future<Map<String, dynamic>> authenticateRopc({
    required String discoveryUrl,
    required String clientId,
    required String username,
    required String password,
    String scopes = 'openid profile email',
  }) async {
    final tokenUrl = await resolveTokenEndpoint(discoveryUrl);
    if (tokenUrl == null) {
      throw const OidcAuthException('Could not reach the identity provider.');
    }

    final client = HttpClient()
      ..badCertificateCallback = (_, __, ___) => true;
    final request = await client.postUrl(Uri.parse(tokenUrl));
    request.headers.set('Content-Type', 'application/x-www-form-urlencoded');

    final body = Uri(queryParameters: {
      'grant_type': 'password',
      'client_id': clientId,
      'username': username,
      'password': password,
      'scope': scopes,
    }).query;
    request.write(body);

    final response = await request.close();
    final responseBody = await response.transform(utf8.decoder).join();
    client.close();

    if (response.statusCode != 200) {
      String errorMsg = 'Authentication failed.';
      try {
        final errorJson = json.decode(responseBody) as Map<String, dynamic>;
        final desc = errorJson['error_description'] as String?;
        if (desc != null && desc.isNotEmpty) errorMsg = desc;
      } on Exception {
        // Use the generic message.
      }
      throw OidcAuthException(errorMsg);
    }

    return json.decode(responseBody) as Map<String, dynamic>;
  }

  // ── JWT Helpers ─────────────────────────────────────────────────────────

  /// Best-effort extraction of the username from a JWT ID token.
  ///
  /// Decodes the payload and looks for `preferred_username`, `email`, or
  /// `sub`.  Returns `null` if decoding fails.
  static String? extractUsername(String? idToken) {
    if (idToken == null) return null;
    try {
      final parts = idToken.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final claims = json.decode(decoded) as Map<String, dynamic>;
      return claims['preferred_username'] as String? ??
          claims['email'] as String? ??
          claims['sub'] as String?;
    } on Exception {
      return null;
    }
  }
}

/// Exception thrown when OIDC authentication fails.
class OidcAuthException implements Exception {
  const OidcAuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
