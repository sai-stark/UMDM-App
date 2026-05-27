import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:cdot_security/cdot_security.dart';
import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/device_payload.dart';
import '../models/geo_payload.dart';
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

  static String? get accessToken => _accessToken;
  static String? get refreshToken => _refreshToken;
  static bool get isSessionExpired => _sessionExpired;
  static DateTime? get lastRequestTime => _lastRequestTime;

  static void updateLastRequestTime() {
    _lastRequestTime = DateTime.now();
  }

  static void resetSession() {
    _accessToken = null;
    _refreshToken = null;
    _sessionExpired = false;
    _lastRequestTime = null;
  }

  String get _baseUrl {
    final uri = Uri.parse(config.backendUrl);
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }

  /// Phase 5: Handoff & Token Binding (returns true if handoff succeeded)
  Future<bool> performHandoff() async {
    try {
      debugPrint('[PayloadService] Starting DPoP Hardened Handoff...');
      final keystore = KeystoreService();
      const keyAlias = 'cdot_dpop_key_2026';
      
      // 1. Generate ES256 Keystore key pair if not exists
      final exists = await keystore.keyExists(keyAlias);
      if (!exists) {
        await keystore.generateKeypair(alias: keyAlias);
      }
      final jwk = await keystore.getPublicJwk(keyAlias);
      
      // 2. Mint Agent UUID (Phase 3)
      final agentFactory = AgentUuidFactory();
      final agentUuid = agentFactory.issue();
      
      // 3. Build Nonce (Phase 4)
      final nonceBuilder = NonceBuilder();
      final integrityNonce = nonceBuilder.build(agentUuid);
      
      // 4. Fetch App Check Play Integrity Token
      String? integrityToken;
      try {
        integrityToken = await FirebaseAppCheck.instance.getToken(false);
      } catch (e) {
        debugPrint('[PayloadService] FirebaseAppCheck warning: $e');
        // fallback placeholder for local offline emulator testing
        integrityToken = 'debug_attestation_placeholder';
      }
      
      // 5. POST to EMM backend handoff endpoint
      final dio = Dio();
      final handoffUrl = '$_baseUrl/api/v1/agent/handoff';
      
      final payload = {
        'agent_uuid': agentUuid.id,
        'nonce': integrityNonce.value,
        'integrity_token': integrityToken ?? 'debug_attestation_placeholder',
        'dpop_public_key_jwk': jwk.toJson(),
      };
      
      debugPrint('[PayloadService] Posting to handoff: $handoffUrl');
      final response = await dio.post(handoffUrl, data: payload);
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data as Map<String, dynamic>;
        _accessToken = data['access_token'] as String?;
        _refreshToken = data['refresh_token'] as String?;
        _sessionExpired = false;
        updateLastRequestTime();
        debugPrint('[PayloadService] ✅ Handoff Successful! DPoP Bound Access Token acquired.');
        return true;
      }
      
      debugPrint('[PayloadService] ❌ Handoff returned: ${response.statusCode}');
      return false;
    } catch (e) {
      debugPrint('[PayloadService] ❌ Handoff failed: $e');
      return false;
    }
  }

  /// Build the full JSON body as per spec §6.
  Map<String, dynamic> buildPayload({
    required DeviceSnapshot device,
    required GeoData? geo,
  }) {
    final now = DateTime.now().toUtc();

    final payload = <String, dynamic>{
      'device_type': device.isAndroid ? 'Android' : 'iOS',
      'device_details': device.toPayloadJson(),
      'timestamp': now.toIso8601String(),
      'location_timestamp': geo?.locationTimestamp.toUtc().toIso8601String(),
    };

    if (geo != null) {
      payload['geo_data'] = geo.toJson();
    }

    return payload;
  }

  /// POST [payload] to the configured backend with DPoP interceptor protection.
  Future<PostResult> post(Map<String, dynamic> payload) async {
    // Perform handoff if access token is missing or session was reset
    if (_accessToken == null) {
      final success = await performHandoff();
      if (!success) return PostResult.configError;
    }

    final headers = {
      'Content-Type': 'application/json; charset=utf-8',
    };

    final logger = NetworkLogService.instance;
    final body = jsonEncode(payload);

    // Setup Dio client configured with Keystore DPoP interceptor
    final dio = Dio(BaseOptions(
      connectTimeout: config.httpTimeout,
      receiveTimeout: config.httpTimeout,
    ),);
    
    final keystore = KeystoreService();
    final proofBuilder = DpopProofBuilder(
      keystore: keystore,
      keyAlias: 'cdot_dpop_key_2026',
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
        url: config.backendUrl,
        requestHeaders: headers,
        requestBody: body,
        attempt: attempt,
      );
      final stopwatch = Stopwatch()..start();

      try {
        debugPrint('[PayloadService] Posting Telemetry with DPoP protection to: ${config.backendUrl}');
        final response = await dio.post(
          config.backendUrl,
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
