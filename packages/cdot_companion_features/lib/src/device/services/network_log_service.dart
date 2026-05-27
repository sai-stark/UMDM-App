import 'package:flutter/foundation.dart';

/// A single captured network call (request + response/error).
@immutable
class NetworkLogEntry {
  final String id;
  final DateTime timestamp;
  final String method;
  final String url;
  final Map<String, String> requestHeaders;
  final String? requestBody;
  final int? statusCode;
  final Map<String, String>? responseHeaders;
  final String? responseBody;
  final Duration? duration;
  final String? error;
  final int attempt;

  const NetworkLogEntry({
    required this.id,
    required this.timestamp,
    required this.method,
    required this.url,
    required this.requestHeaders,
    required this.requestBody,
    required this.attempt,
    this.statusCode,
    this.responseHeaders,
    this.responseBody,
    this.duration,
    this.error,
  });

  bool get isSuccess =>
      statusCode != null && statusCode! >= 200 && statusCode! < 300;
  bool get isError => error != null || (statusCode != null && statusCode! >= 400);
  bool get isPending => statusCode == null && error == null;

  NetworkLogEntry copyWith({
    int? statusCode,
    Map<String, String>? responseHeaders,
    String? responseBody,
    Duration? duration,
    String? error,
  }) {
    return NetworkLogEntry(
      id: id,
      timestamp: timestamp,
      method: method,
      url: url,
      requestHeaders: requestHeaders,
      requestBody: requestBody,
      attempt: attempt,
      statusCode: statusCode ?? this.statusCode,
      responseHeaders: responseHeaders ?? this.responseHeaders,
      responseBody: responseBody ?? this.responseBody,
      duration: duration ?? this.duration,
      error: error ?? this.error,
    );
  }
}

/// In-memory ring buffer of recent network calls, exposed as a [ValueListenable]
/// so the debug Network Log screen can rebuild without manual plumbing.
class NetworkLogService {
  NetworkLogService._();
  static final NetworkLogService instance = NetworkLogService._();

  static const int _maxEntries = 200;
  int _counter = 0;

  final ValueNotifier<List<NetworkLogEntry>> entries =
      ValueNotifier<List<NetworkLogEntry>>(const []);

  String beginCall({
    required String method,
    required String url,
    required Map<String, String> requestHeaders,
    String? requestBody,
    int attempt = 0,
  }) {
    final id = '${DateTime.now().microsecondsSinceEpoch}-${_counter++}';
    final entry = NetworkLogEntry(
      id: id,
      timestamp: DateTime.now(),
      method: method,
      url: url,
      requestHeaders: Map.unmodifiable(requestHeaders),
      requestBody: requestBody,
      attempt: attempt,
    );
    _push(entry);
    return id;
  }

  void completeCall({
    required String id,
    required int statusCode,
    required Map<String, String> responseHeaders,
    required String responseBody,
    required Duration duration,
  }) {
    _update(
      id,
      (e) => e.copyWith(
        statusCode: statusCode,
        responseHeaders: Map.unmodifiable(responseHeaders),
        responseBody: responseBody,
        duration: duration,
      ),
    );
  }

  void failCall({
    required String id,
    required String error,
    required Duration duration,
  }) {
    _update(
      id,
      (e) => e.copyWith(error: error, duration: duration),
    );
  }

  void clear() {
    entries.value = const [];
  }

  void _push(NetworkLogEntry entry) {
    final list = List<NetworkLogEntry>.from(entries.value)..insert(0, entry);
    if (list.length > _maxEntries) {
      list.removeRange(_maxEntries, list.length);
    }
    entries.value = List.unmodifiable(list);
  }

  void _update(String id, NetworkLogEntry Function(NetworkLogEntry) mutate) {
    final list = List<NetworkLogEntry>.from(entries.value);
    final idx = list.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    list[idx] = mutate(list[idx]);
    entries.value = List.unmodifiable(list);
  }
}
