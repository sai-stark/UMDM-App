import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import 'network_log_service.dart';

/// Thin, read-only client for the UEM console REST API — the backend that
/// serves the management profile and the detailed device summary.
///
/// It deliberately returns decoded JSON (`Map`/`List`) rather than typed
/// models so each feature owns its own parsing. Every call is mirrored into
/// [NetworkLogService] so it shows up in the debug Network Logs screen next to
/// the telemetry traffic.
class UembApiClient {
  UembApiClient(this.config, {Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: config.uembBaseUrl,
                connectTimeout: config.httpTimeout,
                receiveTimeout: config.httpTimeout,
                responseType: ResponseType.json,
              ),
            );

  final AppConfig config;
  final Dio _dio;

  /// `GET /android/profiles/{profileId}` → the full [AndroidProfile] JSON.
  Future<Map<String, dynamic>> getProfile(String profileId) async {
    final data = await _getJson('/android/profiles/$profileId');
    return _asMap(data);
  }

  /// `GET /android/detailed-device-summary?pageNumber&pageSize&ids` → the paged
  /// summary envelope (`{page, content: [...]}`).
  Future<Map<String, dynamic>> getDetailedDeviceSummary(
    String deviceId, {
    int pageNumber = 0,
    int pageSize = 1,
  }) async {
    final data = await _getJson(
      '/android/detailed-device-summary',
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
    final token = config.authToken;
    final headers = <String, String>{
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final logger = NetworkLogService.instance;
    final url = _resolve(path, query);
    final logId = logger.beginCall(
      method: 'GET',
      url: url,
      requestHeaders: _redact(headers),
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
    final base = '${config.uembBaseUrl}$path';
    if (query == null || query.isEmpty) return base;
    final qs = query.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent('${e.value}')}',
        )
        .join('&');
    return '$base?$qs';
  }

  /// Never log a bearer token verbatim.
  Map<String, String> _redact(Map<String, String> headers) {
    if (!headers.containsKey('Authorization')) return headers;
    return {
      ...headers,
      'Authorization': 'Bearer ******',
    };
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
