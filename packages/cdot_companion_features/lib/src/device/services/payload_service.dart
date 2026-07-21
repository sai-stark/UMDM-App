import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:cdot_security/cdot_security.dart';
import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/geo_payload.dart';
import 'device_service.dart';
import 'location_service.dart';
import 'network_log_service.dart';

enum PostResult { success, retryExhausted, configError, unauthorized }

/// Assembles the JSON payload and POSTs it to the MDM backend with
/// RFC 9449 DPoP constraint verification and exponential-backoff retry logic.
class PayloadService {
  final AppConfig config;

  PayloadService(this.config);

  // In-memory session tokens
  static String? _accessToken;
  static String? _refreshToken;
  static bool _sessionExpired = false;
  static DateTime? _lastRequestTime;
  static VoidCallback? onSessionExpired;

  // Session facts returned alongside the tokens by the handoff.
  static String? _deviceId;
  static String? _agentUuid;
  static int? _expiresInSec;
  static String? _tokenType;
  static String? _dpopPublicKeyHash;

  // Guards against overlapping handshake runs (e.g. startup bootstrap racing
  // with a lazy telemetry post that also needs a token).
  static bool _handoffInFlight = false;

  static String? get accessToken => _accessToken;
  static String? get refreshToken => _refreshToken;
  static bool get isSessionExpired => _sessionExpired;
  static DateTime? get lastRequestTime => _lastRequestTime;

  /// Backend UUID of this device, as returned by the handoff. Null until the
  /// handshake completes; callers fall back to `AppConfig.deviceId`.
  static String? get deviceId =>
      (_deviceId != null && _deviceId!.isNotEmpty) ? _deviceId : null;

  /// The `agent_uuid` presented in the most recent handoff.
  static String? get agentUuid => _agentUuid;

  /// Access-token lifetime advertised by the handoff, in seconds.
  static int? get expiresInSec => _expiresInSec;

  /// Token scheme advertised by the handoff (e.g. `DPoP`).
  static String? get tokenType => _tokenType;

  /// JWK thumbprint the issued tokens are bound to.
  static String? get dpopPublicKeyHash => _dpopPublicKeyHash;

  static void updateLastRequestTime() {
    _lastRequestTime = DateTime.now();
  }

  static void resetSession() {
    _accessToken = null;
    _refreshToken = null;
    _sessionExpired = false;
    _lastRequestTime = null;
    _deviceId = null;
    _agentUuid = null;
    _expiresInSec = null;
    _tokenType = null;
    _dpopPublicKeyHash = null;
  }

  /// Runs the post-enrollment agent handshake — Phases 3 → 4 → 5 of the
  /// zero-trust enrollment sequence — and stores the resulting DPoP-bound
  /// session tokens. Returns true when the handoff succeeds.
  ///
  ///   Phase 3  Hardware key generation & state publishing
  ///            (DPoP keypair, agent_uuid, Keyed App State event → step 11)
  ///   Phase 4  Cryptographic payload assembly (nonce + Play Integrity token)
  ///   Phase 5  Hardened handoff & DPoP token binding (POST /agent/handoff)
  ///
  /// Each step is logged with a `[Handshake]` prefix so the whole sequence can
  /// be followed in `flutter logs` / logcat.
  Future<bool> performHandoff() async {
    if (_handoffInFlight) {
      debugPrint('[Handshake] Handoff already in progress — skipping duplicate run.');
      return _accessToken != null;
    }
    _handoffInFlight = true;
    try {
      debugPrint('[Handshake] ════════════════════════════════════════════');
      debugPrint('[Handshake] 🚀 Post-enrollment agent handshake started');

      // ── Phase 3: Hardware Key Generation & State Publishing ─────────────
      debugPrint('[Handshake] ── Phase 3: Hardware Key Generation & State Publishing ──');
      final keystore = KeystoreService();
      const keyAlias = AppConstants.dpopKeyAlias;

      // 3.1  Hardware-backed DPoP keypair (Android Keystore).
      final exists = await keystore.keyExists(keyAlias);
      if (!exists) {
        await keystore.generateKeypair(alias: keyAlias);
        debugPrint('[Handshake] [Phase 3] ✔ Generated DPoP keypair in hardware keystore (alias=$keyAlias).');
      } else {
        debugPrint('[Handshake] [Phase 3] ✔ Reusing existing DPoP keypair (alias=$keyAlias).');
      }
      final jwk = await keystore.getPublicJwk(keyAlias);
      debugPrint('[Handshake] [Phase 3] ✔ DPoP public JWK ready: ${jwk.toJson()}');

      // 3.2  Mint the agent_uuid. Seed it with the device SSAID so the id is
      //      stable across uninstall/reinstall (same signing key); falls back
      //      to a random uuid4 if the platform id is unavailable.
      final deviceId = await DeviceService().androidId();
      final agentUuid = AgentUuidFactory().issue(deviceId: deviceId);
      debugPrint('[Handshake] [Phase 3] ✔ Minted agent_uuid=${agentUuid.id} (ttl=${agentUuid.ttl.inMinutes}m).');

      // 3.3  Publish the Keyed App State event (diagram step 11). Best-effort:
      //      surfaces the uuid to the DPC → APPLICATION_REPORT → starts the
      //      backend's 3-minute handoff TTL. Never blocks the handoff.
      try {
        final published = await AppStateReporter().publishAgentUuid(agentUuid.id);
        debugPrint('[Handshake] [Phase 3] ✔ Published Keyed App State event (agent_uuid) → shipped=$published.');
      } catch (e) {
        debugPrint('[Handshake] [Phase 3] ⚠ Keyed App State publish skipped (no DPC?): $e');
      }

      // ── Phase 4: Cryptographic Payload Assembly ─────────────────────────
      debugPrint('[Handshake] ── Phase 4: Cryptographic Payload Assembly ──');

      // 4.1  Derive the nonce = base64url(sha256(agent_uuid || timestamp)).
      final integrityNonce = NonceBuilder().build(agentUuid);
      debugPrint('[Handshake] [Phase 4] ✔ Derived nonce=${integrityNonce.value} from "${integrityNonce.derivationInput}".');

      // 4.2  Request the Play Integrity token (App Check).
      String? integrityToken;
      try {
        integrityToken = await FirebaseAppCheck.instance.getToken(false);
        debugPrint('[Handshake] [Phase 4] ✔ Received Play Integrity token (len=${integrityToken?.length ?? 0}).');
      } catch (e) {
        debugPrint('[Handshake] [Phase 4] ⚠ Integrity token unavailable, using debug placeholder: $e');
        integrityToken = 'debug_attestation_placeholder';
      }

      // ── Phase 5: Hardened Handoff & Token Binding ───────────────────────
      debugPrint('[Handshake] ── Phase 5: Hardened Handoff & Token Binding ──');
      final dio = Dio();
      final handoffUrl = config.agentHandoffUrl;
      final payload = {
        'agent_uuid': agentUuid.id,
        'nonce': integrityNonce.value,
        'integrity_token': integrityToken ?? 'debug_attestation_placeholder',
        'dpop_public_key_jwk': jwk.toJson(),
      };

      // 5.1  POST the hardened handoff payload.
      debugPrint('[Handshake] [Phase 5] → POST $handoffUrl  body=${jsonEncode(payload)}');
      final response = await dio.post(handoffUrl, data: payload);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = _asMap(response.data);
        _accessToken = _str(data, ['accessToken', 'access_token']);
        _refreshToken = _str(data, ['refreshToken', 'refresh_token']);
        _expiresInSec = data['expiresIn'] as int? ?? data['expires_in'] as int?;
        _tokenType = _str(data, ['tokenType', 'token_type']);
        _dpopPublicKeyHash =
            _str(data, ['dpopPublicKeyHash', 'dpop_public_key_hash']);
        _deviceId = _str(data, ['deviceId', 'device_id']);
        _agentUuid = agentUuid.id;
        _sessionExpired = false;
        updateLastRequestTime();
        // 5.2  DPoP-bound session tokens received — handshake complete.
        debugPrint('[Handshake] [Phase 5] ✔ Received ${_tokenType ?? "DPoP"}-bound session tokens '
            '(access+refresh, expiresIn=${_expiresInSec ?? "?"}s, keyHash=${_dpopPublicKeyHash ?? "-"}).');
        // 5.3  The deviceId drives every subsequent UEM console call — the
        //      detailed device summary, and the profile id it carries.
        debugPrint(
          deviceId != null
              ? '[Handshake] [Phase 5] ✔ Resolved deviceId=$deviceId from handoff.'
              : '[Handshake] [Phase 5] ⚠ Handoff returned no deviceId — console calls fall back to config.',
        );
        debugPrint('[Handshake] 🎉 Handshake complete.');
        debugPrint('[Handshake] ════════════════════════════════════════════');
        return true;
      }

      debugPrint('[Handshake] [Phase 5] ❌ Handoff returned HTTP ${response.statusCode}.');
      return false;
    } catch (e) {
      debugPrint('[Handshake] ❌ Handshake failed: $e');
      return false;
    } finally {
      _handoffInFlight = false;
    }
  }

  /// Reads the first present key out of a decoded JSON map, treating empty
  /// strings as absent. The backend has shipped both camelCase and snake_case
  /// spellings, so accept either.
  static String? _str(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  static Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    }
    return const {};
  }

  /// Build the telemetry body: where the device is, and when.
  ///
  /// Location only. Hardware, OS, battery and storage are not sent — the
  /// backend already holds those on the device record it serves back through
  /// the detailed device summary.
  ///
  /// Carries no identity of its own either: the access token is bound to this
  /// device's DPoP key, so the server derives the device from the credential
  /// rather than trusting a client-supplied id.
  ///
  /// [locationStatus] is always reported. When it is anything but `granted`
  /// there is no [geo] to send, and the payload says why rather than going out
  /// silently short of a location.
  Map<String, dynamic> buildPayload({
    required GeoData? geo,
    required LocationPermissionStatus locationStatus,
  }) {
    final now = DateTime.now().toUtc();

    final payload = <String, dynamic>{
      'timestamp': now.toIso8601String(),
      'location_status': locationStatus.wireName,
      'location_timestamp': geo?.locationTimestamp.toUtc().toIso8601String(),
    };

    if (geo != null) {
      payload['geo_data'] = geo.toJson();
    }

    return payload;
  }

  /// POST [payload] to the configured backend with DPoP interceptor protection.
  Future<PostResult> post(Map<String, dynamic> payload) async {
    final logger = NetworkLogService.instance;
    final body = jsonEncode(payload);
    final telemetryUrl = config.agentTelemetryUrl;

    // Log the assembled payload before anything can stop it going out — a
    // handoff failure below means the request is never attempted, and a
    // payload you can't see is a payload you can't debug.
    debugPrint('[PayloadService] Telemetry payload → POST $telemetryUrl  body=$body');

    // Perform handoff if access token is missing or session was reset
    if (_accessToken == null) {
      final success = await performHandoff();
      if (!success) {
        // Record the un-sent payload so it still shows up in the debug
        // Network Logs screen, flagged with why it never left the device.
        final logId = logger.beginCall(
          method: 'POST',
          url: telemetryUrl,
          requestHeaders: const {'Content-Type': 'application/json; charset=utf-8'},
          requestBody: body,
        );
        logger.failCall(
          id: logId,
          error: 'Not sent — agent handoff failed, no access token.',
          duration: Duration.zero,
        );
        debugPrint('[PayloadService] ❌ Payload NOT sent: handoff failed (no access token).');
        return PostResult.configError;
      }
    }

    final headers = {
      'Content-Type': 'application/json; charset=utf-8',
    };

    // Setup Dio client configured with Keystore DPoP interceptor
    final dio = Dio(BaseOptions(
      connectTimeout: config.httpTimeout,
      receiveTimeout: config.httpTimeout,
    ),);
    
    final keystore = KeystoreService();
    final proofBuilder = DpopProofBuilder(
      keystore: keystore,
      keyAlias: AppConstants.dpopKeyAlias,
    );
    final nonceCache = DpopNonceCache();
    
    dio.interceptors.add(DpopInterceptor(
      dio: dio,
      proofBuilder: proofBuilder,
      nonceCache: nonceCache,
      accessTokenProvider: () async => _accessToken,
    ),);

    for (int attempt = 0; attempt <= config.retryCount; attempt++) {
      final logId = logger.beginCall(
        method: 'POST',
        url: telemetryUrl,
        requestHeaders: headers,
        requestBody: body,
        attempt: attempt,
      );
      final stopwatch = Stopwatch()..start();

      try {
        debugPrint('[PayloadService] Posting Telemetry with DPoP protection to: $telemetryUrl');
        final response = await dio.post(
          telemetryUrl,
          data: payload,
          options: Options(headers: headers),
        );
        stopwatch.stop();

        logger.completeCall(
          id: logId,
          statusCode: response.statusCode ?? 200,
          responseHeaders: response.headers.map.map((k, v) => MapEntry(k, v.join(', '))),
          responseBody: jsonEncode(response.data),
          duration: stopwatch.elapsed,
        );

        if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
          updateLastRequestTime();
          return PostResult.success;
        }

        if (response.statusCode == 401) {
          _sessionExpired = true;
          onSessionExpired?.call();
          return PostResult.unauthorized;
        }

        if (response.statusCode != null && response.statusCode! >= 400 && response.statusCode! < 500) {
          return PostResult.retryExhausted;
        }

        if (attempt < config.retryCount) {
          await _backoffDelay(attempt);
        }
      } on DioException catch (e) {
        stopwatch.stop();
        
        final statusCode = e.response?.statusCode;
        logger.failCall(
          id: logId,
          error: e.toString(),
          duration: stopwatch.elapsed,
        );

        if (statusCode == 401) {
          _sessionExpired = true;
          debugPrint('[PayloadService] ❌ Telemetry rejected with 401 (Session expired!)');
          onSessionExpired?.call();
          return PostResult.unauthorized;
        }

        if (attempt < config.retryCount) {
          await _backoffDelay(attempt);
        }
      } catch (e) {
        stopwatch.stop();
        logger.failCall(
          id: logId,
          error: e.toString(),
          duration: stopwatch.elapsed,
        );
        if (attempt < config.retryCount) {
          await _backoffDelay(attempt);
        }
      }
    }

    return PostResult.retryExhausted;
  }

  Future<void> _backoffDelay(int attempt) {
    final delays = AppConstants.retryDelays;
    final delay = attempt < delays.length
        ? delays[attempt]
        : delays.last;
    return Future.delayed(delay);
  }
}
