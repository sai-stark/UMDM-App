import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// An NTP server on loopback that answers with `now + skew`, so the client's
/// packet construction, originate echo and offset arithmetic are all exercised
/// against a real socket without reaching the network.
class _FakeNtpServer {
  _FakeNtpServer._(this._socket);

  final RawDatagramSocket _socket;
  int get port => _socket.port;

  /// How far ahead of this machine the fake server's clock runs.
  Duration skew = Duration.zero;

  /// Stratum to report; 0 makes the reply a kiss-o'-death.
  int stratum = 2;

  /// When true, the originate timestamp is filled with rubbish instead of the
  /// client's transmit timestamp.
  bool corruptOriginate = false;

  /// When true, nothing is sent back at all.
  bool silent = false;

  static Future<_FakeNtpServer> start() async {
    final socket =
        await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
    final server = _FakeNtpServer._(socket);
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final request = socket.receive();
      if (request == null || server.silent) return;
      socket.send(server._reply(request.data), request.address, request.port);
    });
    return server;
  }

  Uint8List _reply(Uint8List request) {
    final reply = Uint8List(48);
    final out = ByteData.view(reply.buffer);
    out.setUint8(0, 0x24); // LI = 0, VN = 4, Mode = 4 (server)
    out.setUint8(1, stratum);

    // Originate = the client's transmit timestamp, echoed back.
    for (var i = 0; i < 8; i++) {
      reply[24 + i] = corruptOriginate ? 0xAA : request[40 + i];
    }

    final serverNow = DateTime.now().toUtc().add(skew);
    _writeTimestamp(out, 32, serverNow); // receive
    _writeTimestamp(out, 40, serverNow); // transmit
    return reply;
  }

  static void _writeTimestamp(ByteData packet, int offset, DateTime time) {
    final micros = time.toUtc().microsecondsSinceEpoch;
    final seconds = (micros ~/ 1000000) + 2208988800;
    final fraction = ((micros % 1000000) * 0x100000000) ~/ 1000000;
    packet.setUint32(offset, seconds & 0xFFFFFFFF);
    packet.setUint32(offset + 4, fraction & 0xFFFFFFFF);
  }

  void close() => _socket.close();
}

/// Answers every request with a canned body, so the time-endpoint leg can be
/// tested without a backend.
class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.body, {this.statusCode = 200});

  final String body;
  final int statusCode;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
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

void main() {
  final clock = ServerClock.instance;

  void resetAll() {
    clock.reset();
    TimeSyncService.instance.reset();
  }

  setUp(resetAll);
  tearDown(resetAll);

  group('SntpClient', () {
    late _FakeNtpServer server;

    setUp(() async => server = await _FakeNtpServer.start());
    tearDown(() => server.close());

    test('measures the offset of a server running ahead', () async {
      server.skew = const Duration(seconds: 42);

      final sample = await const SntpClient()
          .query('127.0.0.1', port: server.port);

      expect(sample.stratum, 2);
      expect(
        (sample.offset - const Duration(seconds: 42)).abs(),
        lessThan(const Duration(milliseconds: 500)),
      );
      // On loopback the round trip is sub-millisecond, so the residual error
      // it implies is negligible.
      expect(sample.roundTrip, lessThan(const Duration(milliseconds: 500)));
      expect(
        sample.serverUtc.difference(sample.measuredAt),
        sample.offset,
      );
    });

    test('measures the offset of a server running behind', () async {
      server.skew = const Duration(minutes: -9);

      final sample = await const SntpClient()
          .query('127.0.0.1', port: server.port);

      expect(sample.offset.isNegative, isTrue);
      expect(
        (sample.offset + const Duration(minutes: 9)).abs(),
        lessThan(const Duration(milliseconds: 500)),
      );
    });

    test('refuses a reply that does not echo our transmit timestamp', () async {
      server.corruptOriginate = true;

      await expectLater(
        const SntpClient().query('127.0.0.1', port: server.port),
        throwsA(isA<SntpException>().having(
          (e) => e.message,
          'message',
          contains('originate'),
        ),),
      );
    });

    test('refuses a kiss-o\'-death', () async {
      server.stratum = 0;

      await expectLater(
        const SntpClient().query('127.0.0.1', port: server.port),
        throwsA(isA<SntpException>()),
      );
    });

    test('gives up on a server that never answers', () async {
      server.silent = true;

      await expectLater(
        const SntpClient().query(
          '127.0.0.1',
          port: server.port,
          timeout: const Duration(milliseconds: 400),
        ),
        throwsA(isA<SntpException>()),
      );
    });
  });

  group('ClockSource precedence', () {
    test('a Date header does not undo a fresh NTP sample', () {
      final truth = DateTime.now().toUtc().add(const Duration(seconds: 30));
      expect(
        clock.learnFromInstant(truth,
            source: ClockSource.ntp, detail: 'ntp.example',),
        isTrue,
      );

      final wrong = DateTime.now().toUtc().add(const Duration(hours: 3));
      expect(clock.learnFrom(HttpDate.format(wrong), source: 'proxy'), isFalse);

      expect(clock.sourceKind, ClockSource.ntp);
      expect(
        (clock.offset - const Duration(seconds: 30)).abs(),
        lessThan(const Duration(seconds: 1)),
      );
    });

    test('NTP replaces a time-endpoint sample', () {
      clock.learnFromInstant(
        DateTime.now().toUtc().add(const Duration(seconds: 5)),
        source: ClockSource.timeApi,
        detail: 'endpoint',
      );
      expect(
        clock.learnFromInstant(
          DateTime.now().toUtc().add(const Duration(seconds: 30)),
          source: ClockSource.ntp,
          detail: 'ntp.example',
        ),
        isTrue,
      );
      expect(clock.sourceKind, ClockSource.ntp);
      expect(clock.source, 'ntp.example');
    });

    test('the device clock is never a sample', () {
      expect(
        clock.learnFromInstant(DateTime.now().toUtc(),
            source: ClockSource.device,),
        isFalse,
      );
      expect(clock.isSynced, isFalse);
    });
  });

  group('TimeSyncService', () {
    test('falls back to the time endpoint when no NTP server answers',
        () async {
      final truth = DateTime.now().toUtc().add(const Duration(minutes: 4));
      final adapter = _StubAdapter(
        jsonEncode({'serverTimeEpochMillis': truth.millisecondsSinceEpoch}),
      );
      final dio = Dio()..httpClientAdapter = adapter;

      final result = await TimeSyncService.instance.sync(
        // Reserved by RFC 2606 — guaranteed not to resolve.
        ntpServers: const ['ntp.invalid'],
        timeApiUrl: 'https://example.test/uemb/api/admin/keycloak/time',
        ntpTimeout: const Duration(milliseconds: 400),
        dio: dio,
      );

      expect(adapter.calls, 1);
      expect(result.source, ClockSource.timeApi);
      expect(result.isSynced, isTrue);
      expect(
        (result.offset - const Duration(minutes: 4)).abs(),
        lessThan(const Duration(seconds: 1)),
      );
      expect(clock.sourceKind, ClockSource.timeApi);

      // Every failed link is recorded, not just the one that answered.
      expect(result.steps.first.source, ClockSource.ntp);
      expect(result.steps.first.succeeded, isFalse);
    });

    test('falls back to the device clock when nothing answers', () async {
      final result = await TimeSyncService.instance.sync(
        ntpServers: const ['ntp.invalid'],
        timeApiUrl: null,
        ntpTimeout: const Duration(milliseconds: 400),
      );

      expect(result.source, ClockSource.device);
      expect(result.isSynced, isFalse);
      expect(result.offset, Duration.zero);
      expect(clock.isSynced, isFalse);
    });

    test('keeps an earlier sample rather than reverting to the device clock',
        () async {
      clock.learnFromInstant(
        DateTime.now().toUtc().add(const Duration(seconds: 20)),
        source: ClockSource.ntp,
        detail: 'ntp.example',
      );

      final result = await TimeSyncService.instance.sync(
        ntpServers: const ['ntp.invalid'],
        timeApiUrl: null,
        ntpTimeout: const Duration(milliseconds: 400),
      );

      expect(result.source, ClockSource.device);
      expect(clock.sourceKind, ClockSource.ntp);
      expect(
        (clock.offset - const Duration(seconds: 20)).abs(),
        lessThan(const Duration(seconds: 1)),
      );
    });

    test('reads a seconds-resolution epoch as well as milliseconds', () async {
      final truth = DateTime.now().toUtc().add(const Duration(hours: 1));
      final adapter = _StubAdapter(
        jsonEncode({'serverTime': truth.millisecondsSinceEpoch ~/ 1000}),
      );

      final result = await TimeSyncService.instance.sync(
        ntpServers: const [],
        timeApiUrl: 'https://example.test/time',
        dio: Dio()..httpClientAdapter = adapter,
      );

      expect(result.source, ClockSource.timeApi);
      expect(
        (result.offset - const Duration(hours: 1)).abs(),
        lessThan(const Duration(seconds: 2)),
      );
    });

    test('fallBackToTimeApi overrides a fresh NTP sample', () async {
      // NTP puts us 30s ahead — accurate, but not what the server thinks.
      clock.learnFromInstant(
        DateTime.now().toUtc().add(const Duration(seconds: 30)),
        source: ClockSource.ntp,
        detail: 'ntp.example',
      );

      final serverTime = DateTime.now().toUtc().add(const Duration(seconds: 45));
      final adapter = _StubAdapter(
        jsonEncode({
          'serverTimeEpochMillis': serverTime.millisecondsSinceEpoch,
        }),
      );

      final moved = await TimeSyncService.instance.fallBackToTimeApi(
        timeApiUrl: 'https://example.test/time',
        dio: Dio()..httpClientAdapter = adapter,
      );

      expect(moved, isTrue);
      expect(clock.sourceKind, ClockSource.timeApi);
      expect(
        (clock.offset - const Duration(seconds: 45)).abs(),
        lessThan(const Duration(seconds: 1)),
      );
    });

    test('a forced fallback pins NTP off for later syncs', () async {
      final adapter = _StubAdapter(
        jsonEncode({
          'serverTimeEpochMillis': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      final dio = Dio()..httpClientAdapter = adapter;

      await TimeSyncService.instance.fallBackToTimeApi(
        timeApiUrl: 'https://example.test/time',
        dio: dio,
      );
      expect(TimeSyncService.instance.pinnedSource, ClockSource.timeApi);

      // A later full sync must not walk the clock back to NTP. Had it tried,
      // this unresolvable host would have recorded a failed NTP step; there is
      // no NTP step at all because the leg was skipped outright.
      final result = await TimeSyncService.instance.sync(
        ntpServers: const ['ntp.invalid'],
        timeApiUrl: 'https://example.test/time',
        dio: dio,
      );

      expect(result.source, ClockSource.timeApi);
      expect(result.steps.every((s) => s.source != ClockSource.ntp), isTrue);
      expect(clock.sourceKind, ClockSource.timeApi);
    });

    test('fallBackToTimeApi leaves the clock alone when there is no endpoint',
        () async {
      clock.learnFromInstant(
        DateTime.now().toUtc().add(const Duration(seconds: 30)),
        source: ClockSource.ntp,
        detail: 'ntp.example',
      );

      final moved = await TimeSyncService.instance
          .fallBackToTimeApi(timeApiUrl: null);

      expect(moved, isFalse);
      expect(clock.sourceKind, ClockSource.ntp);
      expect(TimeSyncService.instance.pinnedSource, isNull);
    });

    test('fallBackToTimeApi keeps the NTP clock when the endpoint fails',
        () async {
      clock.learnFromInstant(
        DateTime.now().toUtc().add(const Duration(seconds: 30)),
        source: ClockSource.ntp,
        detail: 'ntp.example',
      );

      final moved = await TimeSyncService.instance.fallBackToTimeApi(
        timeApiUrl: 'https://example.test/time',
        dio: Dio()..httpClientAdapter = _StubAdapter('nope', statusCode: 503),
      );

      expect(moved, isFalse);
      expect(clock.sourceKind, ClockSource.ntp);
      expect(
        (clock.offset - const Duration(seconds: 30)).abs(),
        lessThan(const Duration(seconds: 1)),
      );
      // Nothing was proven about NTP, so it stays available.
      expect(TimeSyncService.instance.pinnedSource, isNull);
    });

    test('ensureSynced does not re-run the chain while the sample is fresh',
        () async {
      final adapter = _StubAdapter(
        jsonEncode({
          'serverTimeEpochMillis': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      final dio = Dio()..httpClientAdapter = adapter;

      Future<TimeSyncResult> run() => TimeSyncService.instance.ensureSynced(
            ntpServers: const [],
            timeApiUrl: 'https://example.test/time',
            dio: dio,
          );

      await run();
      await run();

      expect(adapter.calls, 1);
    });
  });
}
