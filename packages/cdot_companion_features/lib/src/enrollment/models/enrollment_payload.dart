import 'dart:convert';

/// Which shape an enrollment payload turned out to be.
enum EnrollmentPayloadKind {
  /// The Android Enterprise provisioning bundle a management console renders
  /// into a QR code: a JSON object of `android.app.extra.PROVISIONING_*` keys.
  provisioningJson,

  /// A plain `https://enterprise.google.com/android/enroll?et=…` link.
  enrollmentUrl,

  /// The enrollment token on its own, typed or pasted by the user.
  token,
}

/// An enrollment instruction that has been scanned or typed, normalised into
/// the two things the handoff needs: the **token** and, when the source carried
/// them, the raw **provisioning extras** Android's own work-profile setup
/// understands.
///
/// A console hands out the same enrollment in several shapes, and all of them
/// end up here:
///
/// * the provisioning JSON printed as a QR code, either bare or wrapped in the
///   `{"qrCode": {…}, "enrollmentToken": "…", "enrollmentUrl": "…"}` envelope
///   the UEM API returns;
/// * the enrollment URL alone;
/// * the bare token.
///
/// Whichever arrives, [enrollmentUrl] is always resolvable, so the browser
/// handoff stays available as a fallback even when the direct provisioning
/// intent is not.
class EnrollmentPayload {
  const EnrollmentPayload({
    required this.kind,
    required this.token,
    required this.enrollmentUrl,
    this.provisioningExtras = const {},
    this.adminComponent,
    this.wifiSsid,
  });

  /// Where this payload came from. Drives what the handoff screen can offer:
  /// only [EnrollmentPayloadKind.provisioningJson] carries enough detail for
  /// Android to provision without a round trip through the browser.
  final EnrollmentPayloadKind kind;

  /// The Android Management API enrollment token.
  final String token;

  /// Canonical enrollment link for this token. Taken from the payload when it
  /// supplied one, otherwise rebuilt from [token].
  final Uri enrollmentUrl;

  /// The `android.app.extra.PROVISIONING_*` entries exactly as the QR carried
  /// them, forwarded untouched to the platform channel. Empty unless [kind] is
  /// [EnrollmentPayloadKind.provisioningJson].
  final Map<String, Object?> provisioningExtras;

  /// Flattened `package/class` of the device admin receiver the QR names, kept
  /// separately because it decides whether direct provisioning is possible.
  final String? adminComponent;

  /// Wi-Fi network the QR asks the device to join before provisioning, shown to
  /// the user so an unexpected network is visible before they commit. Null when
  /// the payload carried no Wi-Fi block.
  final String? wifiSsid;

  /// True when the payload carries everything Android needs to start work
  /// profile setup directly, with no browser step.
  bool get supportsDirectProvisioning =>
      adminComponent != null && provisioningExtras.isNotEmpty;

  /// Parses [raw], which is scanned QR text or something the user typed, into
  /// a payload. Returns null when it is not an enrollment instruction at all.
  static EnrollmentPayload? tryParse(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    return _fromJson(value) ?? _fromUrl(value) ?? _fromBareToken(value);
  }

  /// Builds the enrollment link Google serves for [token].
  static Uri urlForToken(String token) => Uri.https(
        'enterprise.google.com',
        '/android/enroll',
        {'et': token},
      );

  // Provisioning JSON.

  static EnrollmentPayload? _fromJson(String value) {
    if (!value.startsWith('{')) return null;

    final Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final Map<String, Object?> envelope = _asStringMap(decoded);

    // The UEM API wraps the provisioning bundle in an envelope alongside the
    // token and URL; a console that prints the bundle straight into the QR
    // sends it unwrapped. Accept both.
    final Map<String, Object?> extras = switch (envelope['qrCode']) {
      final Map<Object?, Object?> qr => _asStringMap(qr),
      _ => envelope.keys.any((k) => k.startsWith(_extraPrefix))
          ? envelope
          : const {},
    };

    final String? token = _tokenFromExtras(extras) ??
        _nonEmptyString(envelope['enrollmentToken']);
    final Uri? url = _httpUri(envelope['enrollmentUrl']);

    // A token can be recovered from the URL, but not the other way round, so a
    // payload with neither is not an enrollment instruction.
    final String? resolvedToken =
        token ?? (url == null ? null : _tokenFromUri(url));
    if (resolvedToken == null) return null;

    return EnrollmentPayload(
      kind: extras.isEmpty
          ? EnrollmentPayloadKind.enrollmentUrl
          : EnrollmentPayloadKind.provisioningJson,
      token: resolvedToken,
      enrollmentUrl: url ?? urlForToken(resolvedToken),
      provisioningExtras: extras,
      adminComponent: _nonEmptyString(extras[_adminComponentKey]),
      wifiSsid: _nonEmptyString(extras[_wifiSsidKey]),
    );
  }

  /// Digs the enrollment token out of the DPC's private extras bundle.
  static String? _tokenFromExtras(Map<String, Object?> extras) {
    final Object? bundle = extras[_adminExtrasBundleKey];
    if (bundle is! Map) return null;
    return _nonEmptyString(_asStringMap(bundle)[_cloudDpcTokenKey]);
  }

  // Enrollment URL.

  static EnrollmentPayload? _fromUrl(String value) {
    final Uri? uri = _httpUri(value);
    if (uri == null) return null;
    final String? token = _tokenFromUri(uri);
    if (token == null) return null;
    return EnrollmentPayload(
      kind: EnrollmentPayloadKind.enrollmentUrl,
      token: token,
      enrollmentUrl: uri,
    );
  }

  static String? _tokenFromUri(Uri uri) =>
      _nonEmptyString(uri.queryParameters['et']) ??
      _nonEmptyString(uri.queryParameters['enrollment_token']);

  // Bare token.

  static EnrollmentPayload? _fromBareToken(String value) {
    if (!_tokenPattern.hasMatch(value)) return null;
    return EnrollmentPayload(
      kind: EnrollmentPayloadKind.token,
      token: value,
      enrollmentUrl: urlForToken(value),
    );
  }

  // Helpers.

  static Map<String, Object?> _asStringMap(Map<Object?, Object?> source) => {
        for (final MapEntry<Object?, Object?> e in source.entries)
          if (e.key is String) e.key! as String: e.value,
      };

  static String? _nonEmptyString(Object? value) {
    if (value is! String) return null;
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// `Uri.tryParse` accepts nearly any text, so a real http(s) URL has to be
  /// confirmed by scheme and host rather than by parsing alone.
  static Uri? _httpUri(Object? value) {
    final String? text = _nonEmptyString(value);
    if (text == null) return null;
    final Uri? uri = Uri.tryParse(text);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    return uri;
  }

  static const String _extraPrefix = 'android.app.extra.';
  static const String _adminExtrasBundleKey =
      '${_extraPrefix}PROVISIONING_ADMIN_EXTRAS_BUNDLE';
  static const String _adminComponentKey =
      '${_extraPrefix}PROVISIONING_DEVICE_ADMIN_COMPONENT_NAME';
  static const String _wifiSsidKey = '${_extraPrefix}PROVISIONING_WIFI_SSID';
  static const String _cloudDpcTokenKey =
      'com.google.android.apps.work.clouddpc.EXTRA_ENROLLMENT_TOKEN';

  /// Enrollment tokens are 20 upper-case alphanumerics today; the bound is kept
  /// loose so a format change does not reject a valid code, but tight enough
  /// that arbitrary scanned text is not mistaken for one.
  static final RegExp _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{8,64}$');
}
