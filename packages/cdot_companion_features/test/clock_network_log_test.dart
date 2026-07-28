import 'dart:convert';
import 'dart:typed_data';

import 'package:cdot_companion_features/src/device/config/app_config.dart';
import 'package:cdot_companion_features/src/device/services/clock_sync_service.dart';
import 'package:cdot_companion_features/src/device/services/network_log_service.dart';
import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers the time endpoint with a canned body, without a network.
class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.body, {this.statusCode = 200});

  final String body;
  final int statusCode;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      body,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

AppConfig _config({
  List<String> ntpServers = const [],
  String timeApiPath = '/api/admin/keycloak/time',
}) {
  return AppConfig(
    baseUrl: 'https://example.test/uemb',
    pollingIntervalSec: 30,
    autoRefreshEnabled: false,
    httpTimeoutSec: 5,
    retryCount: 0,
    collectSerial: false,
    enableGeocoding: false,
    debugMode: true,
    dummyString: '',
    ntpServers: ntpServers,
    ntpTimeoutSec: 1,
    timeApiPath: timeApiPath,
  );
}

void main() {
  final log = NetworkLogService.instance;

  setUp(() {
    log.clear();
    ServerClock.instance.reset();
    TimeSyncService.instance.reset();
  });

  tearDown(() {
    ClockSyncService.timeApiAdapter = null;
    log.clear();
    ServerClock.instance.reset();
    TimeSyncService.instance.reset();
  });

  test('the time endpoint call lands in the network log', () async {
    final serverTime = DateTime.now().toUtc().add(const Duration(seconds: 12));
    ClockSyncService.timeApiAdapter = _StubAdapter(
      jsonEncode({'serverTimeEpochMillis': serverTime.millisecondsSinceEpoch}),
    );

    final result = await ClockSyncService.sync(_config());
    expect(result.source, ClockSource.timeApi);

    final entry = log.entries.value.singleWhere(
      (e) => e.url.contains('/api/admin/keycloak/time'),
    );
    expect(entry.method, 'GET');
    expect(entry.statusCode, 200);
    expect(entry.responseBody, contains('serverTimeEpochMillis'));
    expect(entry.duration, isNotNull);
  });

  test('a failing time endpoint is logged with its status', () async {
    ClockSyncService.timeApiAdapter = _StubAdapter(
      jsonEncode({'error': 'upstream unavailable'}),
      statusCode: 503,
    );

    final result = await ClockSyncService.sync(_config());
    expect(result.source, ClockSource.device);

    final entry = log.entries.value.singleWhere(
      (e) => e.url.contains('/api/admin/keycloak/time'),
    );
    expect(entry.statusCode, 503);
    expect(entry.isError, isTrue);
    expect(entry.responseBody, contains('upstream unavailable'));
  });

  test('an NTP exchange lands in the network log as its own SNTP entry',
      () async {
    ClockSyncService.timeApiAdapter = _StubAdapter(
      jsonEncode({
        'serverTimeEpochMillis': DateTime.now().millisecondsSinceEpoch,
      }),
    );

    // Reserved by RFC 2606, so the query fails fast — what is under test is
    // that the UDP attempt is recorded at all, not that it succeeds. Nothing
    // else in the app can log it: it never passes through Dio.
    await ClockSyncService.sync(_config(ntpServers: const ['ntp.invalid']));

    final entry =
        log.entries.value.singleWhere((e) => e.method == 'SNTP');
    expect(entry.url, 'udp://ntp.invalid:123');
    expect(entry.isError, isTrue);
    expect(entry.error, contains('DNS'));
    expect(entry.requestBody, contains('ntpdate -qu ntp.invalid'));

    // Both legs are visible, in the order they were tried.
    expect(log.entries.value.length, 2);
    expect(log.entries.value.last.method, 'SNTP');
  });

  test('the time endpoint is not called at all when it is disabled', () async {
    ClockSyncService.timeApiAdapter =
        _StubAdapter(jsonEncode({'serverTimeEpochMillis': 0}));

    final result = await ClockSyncService.sync(_config(timeApiPath: ''));

    expect(result.source, ClockSource.device);
    expect(log.entries.value, isEmpty);
  });
}
