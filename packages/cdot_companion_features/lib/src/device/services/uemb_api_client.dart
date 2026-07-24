import 'dart:convert';

import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import 'dpop_proof_log.dart';
import 'network_log_service.dart';
import 'payload_service.dart';

/// Thin, read-only client for the UEM console REST API — the backend that
/// serves the management profile and the detailed device summary.
///
/// It deliberately returns decoded JSON (`Map`/`List`) rather than typed
/// models so each feature owns its own parsing. Every call is mirrored into
/// [NetworkLogService] so it shows up in the debug Network Logs screen next to
/// the telemetry traffic.
///
/// Like every call except the handoff, requests are DPoP-bound: a
/// [DpopInterceptor] attaches `Authorization: DPoP <token>` plus a freshly
/// signed `DPoP` proof, and replays once when the server demands a nonce.
class UembApiClient {
  UembApiClient(this.config, {Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: config.baseUrl,
                connectTimeout: config.httpTimeout,
                receiveTimeout: config.httpTimeout,
                responseType: ResponseType.json,
              ),
            ) {
    if (_dio.interceptors.whereType<DpopInterceptor>().isEmpty) {
      _dio.interceptors.add(
        DpopInterceptor(
          dio: _dio,
          proofBuilder: DpopProofBuilder(
            keystore: KeystoreService(),
            keyAlias: AppConstants.dpopKeyAlias,
            htm: config.dpopHtm,
            htu: config.dpopHtu,
            incrementIat: config.incrementIat,
            decrementIat: config.decrementIat,
            onProofSigned: dpopProofLogger(
              config,
              tag: '[UembApi]',
              request: 'a UEM console call',
            ),
          ),
          nonceCache: DpopNonceCache(),
          // Prefer the DPoP-bound access token minted by the handoff; fall
          // back to the enrollment token the DPC pushed via managed config.
          accessTokenProvider: () async =>
              PayloadService.accessToken ?? config.authToken,
        ),
      );
    }
  }

  final AppConfig config;
  final Dio _dio;

  /// `GET /{platform}/devices/{deviceId}/effective-profile` → the full
  /// [AndroidProfile] JSON currently in force on the device.
  Future<Map<String, dynamic>> getEffectiveProfile(String deviceId) async {
    final data = await _getJson(
      config
          .path(AppConstants.effectiveProfilePath)
          .replaceAll('{deviceId}', deviceId),
    );
    return _asMap(data);
  }

  /// `GET /{platform}/devices/{deviceId}/applications?pageNumber&pageSize` →
  /// one page of the device's installed applications (`{page, content: [...]}`).
  Future<Map<String, dynamic>> getDeviceApplications(
    String deviceId, {
    int pageNumber = 0,
    int pageSize = 20,
  }) async {
    final data = await _getJson(
      config
          .path(AppConstants.applicationsPath)
          .replaceAll('{deviceId}', deviceId),
      query: {
        'pageNumber': pageNumber,
        'pageSize': pageSize,
      },
    );
    return _asMap(data);
  }

  /// `GET /{platform}/detailed-device-summary?pageNumber&pageSize&ids` → the
  /// paged summary envelope (`{page, content: [...]}`).
  Future<Map<String, dynamic>> getDetailedDeviceSummary(
    String deviceId, {
    int pageNumber = 0,
    int pageSize = 1,
  }) async {
    final data = await _getJson(
      config.path(AppConstants.deviceSummaryPath),
      query: {
        'pageNumber': pageNumber,
        'pageSize': pageSize,
        'ids': deviceId,
      },
    );
    return _asMap(data);
  }

  // ── internals ──────────────────────────────────────────────────────────────

  Future<Object?> _getJson(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    // Every endpoint but the handoff is authenticated. Without a token the
    // request can only come back 401, so don't spend a round trip on it —
    // fail here with something the screen can show instead.
    final token = PayloadService.accessToken ?? config.authToken;
    if (token == null || token.isEmpty) {
      debugPrint('[UembApi] ✖ $path not sent — no session token (handoff incomplete).');
      throw DeviceIdentityException.noSession;
    }

    final headers = <String, String>{
      'Accept': 'application/json',
    };

    // `Authorization` / `DPoP` are added by the interceptor after this point,
    // so the log records them as placeholders rather than omitting them.
    final loggedHeaders = <String, String>{
      ...headers,
      'Authorization': 'DPoP ******',
      'DPoP': '<proof jwt>',
    };

    final logger = NetworkLogService.instance;
    final url = _resolve(path, query);
    final logId = logger.beginCall(
      method: 'GET',
      url: url,
      requestHeaders: loggedHeaders,
    );
    final stopwatch = Stopwatch()..start();

    try {
      debugPrint('[UembApi] → GET $url');
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(headers: headers),
      );
      stopwatch.stop();

      logger.completeCall(
        id: logId,
        statusCode: response.statusCode ?? 0,
        responseHeaders:
            response.headers.map.map((k, v) => MapEntry(k, v.join(', '))),
        responseBody: jsonEncode(response.data),
        duration: stopwatch.elapsed,
      );

      final code = response.statusCode ?? 0;
      if (code < 200 || code >= 300) {
        throw UembApiException('HTTP $code', statusCode: code);
      }
      return response.data;
    } on DioException catch (e) {
      stopwatch.stop();
      logger.failCall(
        id: logId,
        error: e.toString(),
        duration: stopwatch.elapsed,
      );
      throw UembApiException(
        e.message ?? 'Request failed',
        statusCode: e.response?.statusCode,
      );
    }
  }

  String _resolve(String path, Map<String, dynamic>? query) {
    final base = '${config.baseUrl}$path';
    if (query == null || query.isEmpty) return base;
    final qs = query.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent('${e.value}')}',
        )
        .join('&');
    return '$base?$qs';
  }

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    }
    throw const UembApiException('Unexpected response shape');
  }
}

/// Raised when the device or profile id a screen needs could not be resolved —
/// the handoff did not return one and the DPC pushed none either.
///
/// [toString] is the message verbatim (no exception-class prefix) because the
/// error views render it straight to the user.
class DeviceIdentityException implements Exception {
  const DeviceIdentityException(this.title, this.message);

  /// Short headline for the error view — a missing id is not a network fault,
  /// so screens show this instead of their generic "could not load" title.
  final String title;

  final String message;

  /// The device is not yet registered with the console.
  static const DeviceIdentityException noDeviceId = DeviceIdentityException(
    'Device not registered yet',
    "This device isn't registered with the management console yet. "
    'It registers automatically once enrollment finishes — pull to refresh '
    'in a moment, or contact your IT administrator if this keeps happening.',
  );

  /// No session token yet, so an authenticated call cannot be attempted.
  static const DeviceIdentityException noSession = DeviceIdentityException(
    'Secure session not established',
    "This device hasn't completed its secure handshake with the management "
    'server, so its details cannot be loaded yet. Pull to refresh to try '
    'again, or contact your IT administrator if this keeps happening.',
  );

  /// The device is known, but no management profile is attached to it.
  static const DeviceIdentityException noProfileId = DeviceIdentityException(
    'No profile assigned',
    'No management profile is assigned to this device yet. '
    'Your IT administrator needs to assign one before policy details can be '
    'shown here.',
  );

  /// The headline to show for [error]: this exception's own [title] when it is
  /// one, otherwise the screen's [fallback].
  static String titleFor(Object error, String fallback) =>
      error is DeviceIdentityException ? error.title : fallback;

  @override
  String toString() => message;
}

/// Raised when a UEM API call fails or returns a non-2xx status.
class UembApiException implements Exception {
  const UembApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode != null
      ? 'UembApiException($statusCode): $message'
      : 'UembApiException: $message';
}
