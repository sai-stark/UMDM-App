import 'dart:convert';

import 'package:dio/dio.dart';

import 'network_log_service.dart';

/// Dio interceptor that mirrors *every* request flowing through the client it
/// is attached to into [NetworkLogService], so the debug Network Logs screen
/// shows all HTTP/HTTPS traffic — the handoff, telemetry, the device summary
/// and the effective profile — rather than only the telemetry post.
///
/// Attach it to each [Dio] instance the app builds. When it sits alongside the
/// `DpopInterceptor`, add it *after* so its `onRequest` runs last and captures
/// the `Authorization` / `DPoP` headers the DPoP interceptor injects (masked
/// before they reach the log).
///
/// A DPoP nonce replay re-dispatches the same request; that produces a fresh
/// log entry per attempt, which is intentional — each round trip is visible.
class NetworkLogInterceptor extends Interceptor {
  NetworkLogInterceptor({NetworkLogService? logger})
      : _logger = logger ?? NetworkLogService.instance;

  final NetworkLogService _logger;

  static const String _idKey = 'cdot.networkLog.id';
  static const String _swKey = 'cdot.networkLog.stopwatch';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final id = _logger.beginCall(
      method: options.method,
      url: options.uri.toString(),
      requestHeaders: _maskHeaders(options.headers),
      requestBody: _stringifyBody(options.data),
      attempt: (options.extra['networkLogAttempt'] as int?) ?? 0,
    );
    options.extra[_idKey] = id;
    options.extra[_swKey] = Stopwatch()..start();
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _record(response.requestOptions, response);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final response = err.response;
    if (response != null) {
      // The server answered (non-2xx, or a client using validateStatus that
      // still routes here) — log it as a completed call with its status/body.
      _record(err.requestOptions, response);
    } else {
      // No response: connection/timeout/cancel — record the failure reason.
      final id = err.requestOptions.extra[_idKey] as String?;
      if (id != null) {
        _logger.failCall(
          id: id,
          error: err.message ?? err.toString(),
          duration: _elapsed(err.requestOptions),
        );
      }
    }
    handler.next(err);
  }

  void _record(RequestOptions options, Response<dynamic> response) {
    final id = options.extra[_idKey] as String?;
    if (id == null) return;
    _logger.completeCall(
      id: id,
      statusCode: response.statusCode ?? 0,
      responseHeaders:
          response.headers.map.map((k, v) => MapEntry(k, v.join(', '))),
      responseBody: _stringifyBody(response.data) ?? '',
      duration: _elapsed(options),
    );
  }

  Duration _elapsed(RequestOptions options) {
    final sw = options.extra[_swKey] as Stopwatch?;
    sw?.stop();
    return sw?.elapsed ?? Duration.zero;
  }

  /// Copies the headers but replaces credential values with a placeholder so a
  /// bearer/DPoP token never lands in an in-memory log the debug screen shows.
  Map<String, String> _maskHeaders(Map<String, dynamic> headers) {
    final masked = <String, String>{};
    headers.forEach((key, value) {
      final lower = key.toLowerCase();
      if (lower == 'authorization') {
        final scheme = value.toString().split(' ').first;
        masked[key] = '$scheme ******';
      } else if (lower == 'dpop') {
        masked[key] = '<proof jwt>';
      } else {
        masked[key] = '$value';
      }
    });
    return masked;
  }

  /// Renders a request/response payload as the string the log stores. Maps and
  /// lists are JSON-encoded so they read the same as on the wire; anything Dio
  /// streams (e.g. [FormData]) is summarised rather than drained.
  String? _stringifyBody(Object? data) {
    if (data == null) return null;
    if (data is String) return data;
    if (data is Map || data is List) {
      try {
        return jsonEncode(data);
      } catch (_) {
        return data.toString();
      }
    }
    if (data is FormData) return '<multipart form-data>';
    return data.toString();
  }
}
