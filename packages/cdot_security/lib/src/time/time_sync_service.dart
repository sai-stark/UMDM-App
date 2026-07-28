import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:dio/dio.dart';

import '../dpop/server_clock.dart';
import 'sntp_client.dart';

/// Receives one line per step of a sync attempt. This package prints nothing
/// itself — pass a sink to see the chain.
typedef TimeSyncLog = void Function(String message);

/// What one link in the fallback chain did.
class TimeSyncStep {
  const TimeSyncStep({
    required this.source,
    required this.target,
    required this.succeeded,
    required this.detail,
  });

  final ClockSource source;

  /// What was asked — the NTP host, or the time endpoint URL.
  final String target;

  final bool succeeded;

  /// The measurement, or the reason it failed.
  final String detail;

  @override
  String toString() =>
      '${succeeded ? "✔" : "✖"} ${source.name} $target — $detail';
}

/// The outcome of a full sync attempt: which link in the chain answered, and
/// what every earlier one did before it.
class TimeSyncResult {
  const TimeSyncResult({
    required this.source,
    required this.deviceUtc,
    required this.resolvedUtc,
    required this.offset,
    required this.detail,
    required this.steps,
    this.roundTrip,
  });

  /// The link that answered. [ClockSource.device] means every one failed and
  /// the device clock stands unverified.
  final ClockSource source;

  /// What the device thought the time was when the chain finished.
  final DateTime deviceUtc;

  /// What the chain concluded it actually is. Equal to [deviceUtc] when
  /// nothing answered.
  final DateTime resolvedUtc;

  /// resolved − device.
  final Duration offset;

  /// Round-trip delay, when the answering source measured one.
  final Duration? roundTrip;

  /// The answering target — NTP host or endpoint URL — or why there wasn't one.
  final String detail;

  /// Every link that was tried, in order.
  final List<TimeSyncStep> steps;

  /// Whether a source other than the device clock answered.
  bool get isSynced => source != ClockSource.device;

  /// True when the device is far enough out that DPoP proofs stamped from its
  /// own clock would fall outside the server's acceptance window.
  bool get isDeviceClockSuspect => offset.abs() > const Duration(seconds: 5);

  @override
  String toString() => 'TimeSyncResult(${source.name}, '
      'offset=${offset.inMilliseconds}ms, from=$detail)';
}

/// Resolves the true time from the first source that answers, in the order the
/// EMM's operators asked for:
///
///   1. **NTP** — an SNTP exchange with the hosts in managed config
///      (`ntp_server`), the equivalent of `ntpdate -qu <host>`. Preferred
///      because it is round-trip corrected and comes from a server that
///      neither the backend nor anything proxying it controls.
///   2. **The backend's time endpoint** — for devices on a network that blocks
///      outbound UDP/123, which is most corporate Wi-Fi.
///   3. **The device clock** — reported as unverified rather than trusted, so
///      the logs say plainly that proofs are being stamped from an unchecked
///      source.
///
/// The winning sample is pushed into [ServerClock], which is what
/// `DpopProofBuilder` stamps `iat` from.
class TimeSyncService {
  TimeSyncService._();

  /// Shared instance — the clock it feeds is shared too.
  static final TimeSyncService instance = TimeSyncService._();

  /// Serialises overlapping syncs: the startup sync and a lazy pre-handoff one
  /// can easily overlap, and running the chain twice at once would just spend
  /// two round trips to learn the same thing.
  Future<TimeSyncResult>? _inFlight;

  /// The most recent completed attempt, for debug surfaces.
  TimeSyncResult? _last;
  TimeSyncResult? get last => _last;

  /// Set by [fallBackToTimeApi] once the server has refused a proof stamped
  /// from NTP. NTP may keep perfect time and still be the wrong answer: what
  /// `iat` is judged against is the *server's* clock, and if the two disagree
  /// by more than its acceptance window, the accurate source is the one that
  /// gets every request rejected. From then on the chain stops preferring it.
  ClockSource? _pinnedSource;

  /// The source the chain has been pinned to, or null while it is free to
  /// prefer NTP.
  ClockSource? get pinnedSource => _pinnedSource;

  /// Forgets the held result and any pinning. For tests and a session reset;
  /// [ServerClock.reset] handles the sample itself.
  void reset() {
    _last = null;
    _pinnedSource = null;
  }

  /// Re-reads the time from the endpoint and adopts it **over** a better-ranked
  /// sample, then pins the chain to it for the rest of the process.
  ///
  /// Call this when the server has rejected a proof: whatever the device
  /// believes the true time to be, the frame that decides whether `iat` is
  /// acceptable is the server's own, and the endpoint reports exactly that.
  ///
  /// Returns true when the clock was actually moved. Never throws.
  Future<bool> fallBackToTimeApi({
    required String? timeApiUrl,
    Duration httpTimeout = const Duration(seconds: 10),
    Dio? dio,
    TimeSyncLog? onLog,
  }) async {
    if (timeApiUrl == null || timeApiUrl.isEmpty) {
      onLog?.call('↻ Server rejected the proof, but no time endpoint is '
          'configured to re-stamp it from — leaving the clock alone.');
      return false;
    }

    final previous = ServerClock.instance;
    final wasFrom = previous.sourceKind;
    final wasOffset = previous.offset;

    onLog?.call('↻ Server rejected a proof stamped from ${wasFrom.name} '
        '(offset ${_signed(wasOffset)}). Re-stamping from the server\'s own '
        'clock: GET $timeApiUrl');

    try {
      final sample = await _queryTimeApi(timeApiUrl, httpTimeout, dio);
      ServerClock.instance.learnFromInstant(
        sample.serverUtc,
        source: ClockSource.timeApi,
        detail: '$timeApiUrl (forced after a rejected proof)',
        roundTrip: sample.roundTrip,
        measuredAt: sample.measuredAt,
        force: true,
      );
      _pinnedSource = ClockSource.timeApi;

      final moved = ServerClock.instance.offset - wasOffset;
      onLog?.call('↻ ✔ Clock moved ${_signed(moved)} — '
          '${wasFrom.name} said ${sample.measuredAt.add(wasOffset).toIso8601String()}, '
          'the server says ${sample.serverUtc.toIso8601String()}.');
      onLog?.call('↻ ✔ DPoP iat will now be stamped from '
          '${ServerClock.instance.now().toIso8601String()}. NTP is pinned off '
          'for the rest of this process.');

      _last = TimeSyncResult(
        source: ClockSource.timeApi,
        deviceUtc: sample.measuredAt,
        resolvedUtc: sample.serverUtc,
        offset: ServerClock.instance.offset,
        roundTrip: sample.roundTrip,
        detail: '$timeApiUrl (forced after a rejected proof)',
        steps: [
          TimeSyncStep(
            source: ClockSource.timeApi,
            target: timeApiUrl,
            succeeded: true,
            detail: 'forced after a proof stamped from ${wasFrom.name} was '
                'rejected; clock moved ${_signed(moved)}',
          ),
        ],
      );
      return true;
    } catch (e) {
      onLog?.call('↻ ✖ Time endpoint failed too — ${_reasonFor(e)}. Keeping '
          'the ${wasFrom.name} clock.');
      return false;
    }
  }

  /// Runs the chain only when the held sample is stale or came from a weaker
  /// source than the chain would produce; otherwise returns the last result
  /// unchanged.
  ///
  /// This is what call sites that just need a trustworthy `iat` should use —
  /// it makes "sync before signing" free once the clock is already good.
  Future<TimeSyncResult> ensureSynced({
    required List<String> ntpServers,
    required String? timeApiUrl,
    Duration ntpTimeout = const Duration(seconds: 5),
    Duration httpTimeout = const Duration(seconds: 10),
    Duration maxAge = const Duration(minutes: 15),
    SntpClient sntp = const SntpClient(),
    Dio? dio,
    TimeSyncLog? onLog,
  }) {
    final held = _last;
    if (held != null &&
        ServerClock.instance.isFreshFrom(ClockSource.timeApi, maxAge)) {
      onLog?.call('Clock already synced from ${held.source.name} '
          '(${held.detail}), ${_ago(ServerClock.instance.syncedAt)} ago — '
          'skipping re-sync.');
      _logNow(onLog);
      return Future.value(held);
    }
    return sync(
      ntpServers: ntpServers,
      timeApiUrl: timeApiUrl,
      ntpTimeout: ntpTimeout,
      httpTimeout: httpTimeout,
      sntp: sntp,
      dio: dio,
      onLog: onLog,
    );
  }

  /// Runs the whole chain unconditionally. Never throws — a chain that fails
  /// end to end returns a [ClockSource.device] result.
  Future<TimeSyncResult> sync({
    required List<String> ntpServers,
    required String? timeApiUrl,
    Duration ntpTimeout = const Duration(seconds: 5),
    Duration httpTimeout = const Duration(seconds: 10),
    SntpClient sntp = const SntpClient(),
    Dio? dio,
    TimeSyncLog? onLog,
  }) {
    final inFlight = _inFlight;
    if (inFlight != null) {
      onLog?.call('Sync already in progress — awaiting it.');
      return inFlight;
    }
    final run = _run(
      ntpServers: ntpServers,
      timeApiUrl: timeApiUrl,
      ntpTimeout: ntpTimeout,
      httpTimeout: httpTimeout,
      sntp: sntp,
      dio: dio,
      onLog: onLog,
    );
    _inFlight = run;
    run.whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
    return run;
  }

  Future<TimeSyncResult> _run({
    required List<String> ntpServers,
    required String? timeApiUrl,
    required Duration ntpTimeout,
    required Duration httpTimeout,
    required SntpClient sntp,
    required Dio? dio,
    required TimeSyncLog? onLog,
  }) async {
    final steps = <TimeSyncStep>[];

    onLog?.call('════════════════════════════════════════════');
    onLog?.call('Resolving true time — device says '
        '${DateTime.now().toUtc().toIso8601String()} (UTC) / '
        '${DateTime.now().toIso8601String()} (local).');

    // ── 1. NTP ────────────────────────────────────────────────────────────
    // Skipped outright once the server has rejected a proof stamped from NTP:
    // re-preferring it would just walk the clock back to the value that was
    // refused. See [fallBackToTimeApi].
    final ntpPinnedOff = _pinnedSource == ClockSource.timeApi;
    if (ntpPinnedOff) {
      onLog?.call('1. NTP  : pinned off — the server rejected a proof stamped '
          'from NTP earlier this process.');
    } else if (ntpServers.isEmpty) {
      onLog?.call('1. NTP  : no server configured (ntp_server is empty) — skipped.');
    }
    for (final host in ntpPinnedOff ? const <String>[] : ntpServers) {
      onLog?.call('1. NTP  : querying $host (timeout ${ntpTimeout.inSeconds}s)…');
      try {
        final sample = await sntp.query(host, timeout: ntpTimeout);
        steps.add(TimeSyncStep(
          source: ClockSource.ntp,
          target: host,
          succeeded: true,
          detail: 'offset=${sample.offset.inMilliseconds}ms '
              'rtt=${sample.roundTrip.inMilliseconds}ms stratum=${sample.stratum}',
        ),);
        onLog?.call('1. NTP  : ✔ $host [${sample.address.address}] answered — '
            'stratum ${sample.stratum}, '
            'offset ${_signed(sample.offset)}, '
            'round trip ${sample.roundTrip.inMilliseconds}ms.');
        return _adopt(
          source: ClockSource.ntp,
          serverUtc: sample.serverUtc,
          measuredAt: sample.measuredAt,
          detail: '$host [${sample.address.address}]',
          roundTrip: sample.roundTrip,
          steps: steps,
          onLog: onLog,
        );
      } catch (e) {
        final reason = e is SntpException ? e.message : '$e';
        steps.add(TimeSyncStep(
          source: ClockSource.ntp,
          target: host,
          succeeded: false,
          detail: reason,
        ),);
        onLog?.call('1. NTP  : ✖ $host failed — $reason');
      }
    }

    // ── 2. Backend time endpoint ──────────────────────────────────────────
    if (timeApiUrl == null || timeApiUrl.isEmpty) {
      onLog?.call('2. API  : no time endpoint configured — skipped.');
    } else {
      onLog?.call('2. API  : GET $timeApiUrl (timeout ${httpTimeout.inSeconds}s)…');
      try {
        final sample = await _queryTimeApi(timeApiUrl, httpTimeout, dio);
        steps.add(TimeSyncStep(
          source: ClockSource.timeApi,
          target: timeApiUrl,
          succeeded: true,
          detail: 'reported=${sample.reported.toIso8601String()} '
              'rtt=${sample.roundTrip.inMilliseconds}ms',
        ),);
        onLog?.call('2. API  : ✔ answered ${sample.reported.toIso8601String()} '
            '(round trip ${sample.roundTrip.inMilliseconds}ms).');
        return _adopt(
          source: ClockSource.timeApi,
          serverUtc: sample.serverUtc,
          measuredAt: sample.measuredAt,
          detail: timeApiUrl,
          roundTrip: sample.roundTrip,
          steps: steps,
          onLog: onLog,
        );
      } catch (e) {
        final reason = _reasonFor(e);
        steps.add(TimeSyncStep(
          source: ClockSource.timeApi,
          target: timeApiUrl,
          succeeded: false,
          detail: reason,
        ),);
        onLog?.call('2. API  : ✖ failed — $reason');
      }
    }

    // ── 3. Device clock ───────────────────────────────────────────────────
    final device = DateTime.now().toUtc();
    steps.add(TimeSyncStep(
      source: ClockSource.device,
      target: 'device RTC',
      succeeded: true,
      detail: device.toIso8601String(),
    ),);
    onLog?.call('3. DEVICE: ⚠ every time source failed — falling back to the '
        'device clock, unverified.');

    // Deliberately not pushed into ServerClock: an earlier good sample, even
    // one taken a while ago, is a better correction than throwing it away in
    // favour of the very clock it exists to correct.
    final held = ServerClock.instance;
    if (held.isSynced) {
      onLog?.call('3. DEVICE: keeping the earlier ${held.sourceKind.name} '
          'sample (offset ${_signed(held.offset)}) rather than discarding it.');
    }

    final result = TimeSyncResult(
      source: ClockSource.device,
      deviceUtc: device,
      resolvedUtc: held.isSynced ? held.now() : device,
      offset: held.isSynced ? held.offset : Duration.zero,
      detail: held.isSynced
          ? 'device clock, corrected by an earlier ${held.sourceKind.name} sample'
          : 'device clock, unverified',
      steps: steps,
    );
    _last = result;
    _logResult(result, onLog);
    return result;
  }

  TimeSyncResult _adopt({
    required ClockSource source,
    required DateTime serverUtc,
    required DateTime measuredAt,
    required String detail,
    required Duration roundTrip,
    required List<TimeSyncStep> steps,
    required TimeSyncLog? onLog,
  }) {
    final taken = ServerClock.instance.learnFromInstant(
      serverUtc,
      source: source,
      detail: detail,
      roundTrip: roundTrip,
      measuredAt: measuredAt,
    );
    if (!taken) {
      onLog?.call('↳ Sample not adopted — a ${ServerClock.instance.sourceKind.name} '
          'sample is still current.');
    }

    final result = TimeSyncResult(
      source: source,
      deviceUtc: measuredAt,
      resolvedUtc: serverUtc,
      offset: serverUtc.difference(measuredAt),
      roundTrip: roundTrip,
      detail: detail,
      steps: steps,
    );
    _last = result;
    _logResult(result, onLog);
    return result;
  }

  void _logResult(TimeSyncResult result, TimeSyncLog? onLog) {
    if (onLog == null) return;
    onLog('────────────────────────────────────────────');
    onLog('Source   : ${result.source.name}  (${result.detail})');
    onLog('Device   : ${result.deviceUtc.toIso8601String()}  (UTC)');
    onLog('Resolved : ${result.resolvedUtc.toIso8601String()}  (UTC)');
    onLog('Local    : ${result.resolvedUtc.toLocal().toIso8601String()}  '
        '(${_utcOffsetLabel(result.resolvedUtc.toLocal())})');
    onLog('Epoch    : ${result.resolvedUtc.millisecondsSinceEpoch} ms');
    onLog('Skew     : ${_signed(result.offset)}'
        '${result.roundTrip == null ? "" : "  (round trip ${result.roundTrip!.inMilliseconds}ms)"}');
    if (result.isDeviceClockSuspect) {
      onLog('⚠ The device clock is off by ${result.offset.inSeconds}s. DPoP '
          'proofs stamped from it would be refused; signing against the '
          'resolved time instead.');
    }
    onLog('DPoP iat will be stamped from: '
        '${ServerClock.instance.now().toIso8601String()}  '
        '(${ServerClock.instance})');
    onLog('════════════════════════════════════════════');
  }

  void _logNow(TimeSyncLog? onLog) {
    onLog?.call('Now: server=${ServerClock.instance.now().toIso8601String()}  '
        'device=${DateTime.now().toUtc().toIso8601String()}  '
        'skew=${_signed(ServerClock.instance.offset)}');
  }

  /// One GET against the time endpoint. Throws when it does not produce a
  /// usable instant, so both callers can report the reason the same way.
  static Future<
      ({
        DateTime reported,
        DateTime serverUtc,
        DateTime measuredAt,
        Duration roundTrip,
      })> _queryTimeApi(String url, Duration httpTimeout, Dio? dio) async {
    final client = dio ??
        Dio(BaseOptions(
          connectTimeout: httpTimeout,
          receiveTimeout: httpTimeout,
          validateStatus: (_) => true,
        ),);
    try {
      final sentAt = DateTime.now().toUtc();
      final response = await client.get<dynamic>(url);
      final receivedAt = DateTime.now().toUtc();
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw StateError('HTTP $status');
      }
      final reported = _readApiTime(response);
      if (reported == null) {
        throw StateError('response carried no recognisable time '
            '(body=${_preview(response.data)})');
      }
      // The endpoint sampled its clock somewhere inside the round trip; the
      // reply had to travel back after that, so the honest estimate of "now"
      // at [receivedAt] adds the return leg. Half the round trip is the
      // standard symmetric guess.
      final roundTrip = receivedAt.difference(sentAt);
      return (
        reported: reported,
        serverUtc:
            reported.add(Duration(microseconds: roundTrip.inMicroseconds ~/ 2)),
        measuredAt: receivedAt,
        roundTrip: roundTrip,
      );
    } finally {
      if (dio == null) client.close(force: true);
    }
  }

  /// Pulls an absolute time out of the endpoint's reply.
  ///
  /// The contract is `{"serverTimeEpochMillis": 1785213459766}`, but a few
  /// equivalent spellings are accepted so a backend rename doesn't silently
  /// drop the whole device fleet back to the device clock. Failing all of
  /// those, the reply's own `Date` header is still an answer to the question
  /// that was asked.
  static DateTime? _readApiTime(Response<dynamic> response) {
    final body = _asMap(response.data);
    const keys = [
      'serverTimeEpochMillis',
      'serverTimeMillis',
      'epochMillis',
      'serverTime',
      'currentTime',
      'time',
      'now',
    ];
    for (final key in keys) {
      final value = body[key];
      if (value is num) return _fromEpoch(value.toInt());
      if (value is String && value.isNotEmpty) {
        final asInt = int.tryParse(value);
        if (asInt != null) return _fromEpoch(asInt);
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed.toUtc();
      }
    }
    final header = response.headers.value('date');
    if (header != null && header.isNotEmpty) {
      try {
        return HttpDate.parse(header);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Epoch values arrive in milliseconds; anything small enough to predate
  /// 1973 in that reading is seconds instead.
  static DateTime _fromEpoch(int value) =>
      value.abs() < 100000000000
          ? DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);

  static Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return decoded.cast<String, dynamic>();
      } catch (_) {
        return const {};
      }
    }
    return const {};
  }

  static String _preview(Object? data) {
    final text = data is String ? data : jsonEncode(data);
    return text.length <= 120 ? text : '${text.substring(0, 120)}…';
  }

  /// A Dio transport failure's useful part is its type and message; anything
  /// else reads well enough as-is.
  static String _reasonFor(Object e) =>
      e is DioException ? '${e.type.name} — ${e.message}' : '$e';

  static String _signed(Duration d) {
    final ms = d.inMilliseconds;
    return '${ms >= 0 ? "+" : ""}${ms}ms';
  }

  static String _ago(DateTime? at) {
    if (at == null) return 'unknown';
    final elapsed = DateTime.now().difference(at);
    return elapsed.inSeconds < 60
        ? '${elapsed.inSeconds}s'
        : '${elapsed.inMinutes}m';
  }

  static String _utcOffsetLabel(DateTime local) {
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hours = offset.inHours.abs().toString().padLeft(2, '0');
    final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return '${local.timeZoneName} UTC$sign$hours:$minutes';
  }
}
