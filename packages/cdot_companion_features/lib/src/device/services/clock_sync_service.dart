import 'package:cdot_security/cdot_security.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import 'network_log_interceptor.dart';
import 'network_log_service.dart';

/// Resolves the true time from managed config's NTP servers, falling back to
/// the backend's time endpoint and finally to the device clock, and prints
/// every step under `[Clock]` so a rejected DPoP proof can be traced to the
/// clock it was stamped from.
///
/// The chain itself lives in `cdot_security`'s [TimeSyncService], which logs
/// nothing and knows nothing about the network log — this is where the app
/// decides to print it, and where both of the calls it makes are wired into
/// the debug Network Logs screen:
///
///  * the time endpoint, through the same [NetworkLogInterceptor] every other
///    HTTP call goes through, and
///  * the NTP exchange, recorded by hand — it is a UDP datagram, so no Dio
///    interceptor can see it.
class ClockSyncService {
  ClockSyncService._();

  /// Client for the time endpoint. Built once and reused so the connection
  /// pool stays warm, and so the Network Logs screen shows these calls next to
  /// the telemetry and console traffic instead of not at all.
  static Dio? _dio;
  static Duration? _dioTimeout;
  static HttpClientAdapter? _timeApiAdapter;

  /// Transport the time endpoint is called through. Tests swap it to answer
  /// without a network; production leaves it null and Dio uses its own. Only
  /// the transport is replaceable — the interceptor wiring around it is the
  /// thing worth testing, so it is always the real one.
  @visibleForTesting
  static set timeApiAdapter(HttpClientAdapter? adapter) {
    _timeApiAdapter = adapter;
    _dio?.close(force: true);
    _dio = null;
    _dioTimeout = null;
  }

  static Dio _timeApiClient(AppConfig config) {
    final timeout = config.timeApiTimeout;
    final held = _dio;
    // Rebuilt when the EMM pushes a different timeout, since managed config
    // refreshes live and a cached client would keep the old one forever.
    if (held != null && _dioTimeout == timeout) return held;
    held?.close(force: true);
    _dioTimeout = timeout;
    final client = Dio(
      BaseOptions(
        connectTimeout: timeout,
        receiveTimeout: timeout,
        // The endpoint's status is inspected rather than thrown on, so a 404
        // or a 503 is reported as the reason the leg failed.
        validateStatus: (_) => true,
      ),
    )..interceptors.add(NetworkLogInterceptor());
    final adapter = _timeApiAdapter;
    if (adapter != null) client.httpClientAdapter = adapter;
    return _dio = client;
  }

  /// SNTP client that mirrors each UDP round trip into the network log.
  static const SntpClient _sntp = SntpClient(onExchange: _recordNtpExchange);

  /// Runs the chain only when the held sample is stale or came from a weaker
  /// source. Safe — and near-free — to call before anything that signs.
  static Future<TimeSyncResult> ensureSynced(AppConfig config) {
    return TimeSyncService.instance.ensureSynced(
      ntpServers: config.ntpServers,
      timeApiUrl: config.timeApiUrl,
      ntpTimeout: config.ntpTimeout,
      httpTimeout: config.timeApiTimeout,
      maxAge: const Duration(seconds: AppConstants.timeSyncMaxAgeSec),
      sntp: _sntp,
      dio: _timeApiClient(config),
      onLog: _log,
    );
  }

  /// Runs the whole chain regardless of what is already held. For the manual
  /// re-sync on the debug screens.
  static Future<TimeSyncResult> sync(AppConfig config) {
    return TimeSyncService.instance.sync(
      ntpServers: config.ntpServers,
      timeApiUrl: config.timeApiUrl,
      ntpTimeout: config.ntpTimeout,
      httpTimeout: config.timeApiTimeout,
      sntp: _sntp,
      dio: _timeApiClient(config),
      onLog: _log,
    );
  }

  /// Re-stamps the clock from the backend's time endpoint after the server has
  /// refused a proof, overriding an NTP sample and pinning NTP off for the
  /// rest of the process.
  ///
  /// NTP can be keeping perfect time and still be the wrong answer: `iat` is
  /// judged against the server's clock, not against true time, and the two are
  /// not guaranteed to agree. When the server says no, its own clock is the
  /// only one worth asking.
  ///
  /// Returns true when the clock actually moved.
  static Future<bool> fallBackToTimeApi(AppConfig config) {
    return TimeSyncService.instance.fallBackToTimeApi(
      timeApiUrl: config.timeApiUrl,
      httpTimeout: config.timeApiTimeout,
      dio: _timeApiClient(config),
      onLog: _log,
    );
  }

  /// A [DpopRetryHook] for [DpopInterceptor]: when the server refuses a proof
  /// that was stamped from NTP, re-stamp from the server's own clock before
  /// the retry is signed.
  ///
  /// Self-limiting — [fallBackToTimeApi] pins NTP off, so every later
  /// rejection finds the clock already switched and does nothing.
  static DpopRetryHook retryHook(AppConfig config) => (_) async {
        if (!isStampedFromNtp) return;
        await fallBackToTimeApi(config);
      };

  /// The most recent chain outcome, or null before the first sync.
  static TimeSyncResult? get last => TimeSyncService.instance.last;

  /// Whether the clock the proofs are stamped from came from NTP, and so is
  /// the thing worth changing when the server refuses one.
  static bool get isStampedFromNtp =>
      ServerClock.instance.sourceKind == ClockSource.ntp;

  /// One line summarising what the clock currently is and where it came from.
  static String describe() {
    final clock = ServerClock.instance;
    final now = clock.now();
    return 'server=${now.toIso8601String()}  '
        'local=${now.toLocal().toIso8601String()}  '
        'device=${DateTime.now().toUtc().toIso8601String()}  '
        'source=${clock.sourceKind.name}  '
        'skew=${clock.offset.inMilliseconds}ms';
  }

  static void _log(String message) => debugPrint('[Clock] $message');

  /// Writes one SNTP round trip into the network log by hand.
  ///
  /// [NetworkLogInterceptor] cannot do this: an NTP query is a UDP datagram on
  /// port 123, not an HTTP request, so it never passes through Dio. The entry
  /// is opened and closed back to back because the exchange is already over by
  /// the time we hear about it — the measured [SntpExchange.elapsed] is what
  /// carries the timing, not the gap between the two calls.
  ///
  /// UDP has no status code. Success is recorded as 200 so the screen's
  /// success/error styling reads correctly; a failure goes through `failCall`
  /// and shows its reason instead.
  static void _recordNtpExchange(SntpExchange exchange) {
    final logger = NetworkLogService.instance;
    final id = logger.beginCall(
      method: 'SNTP',
      url: exchange.url,
      requestHeaders: {
        'Protocol': 'SNTP/4 (RFC 4330) over UDP',
        'Mode': '3 (client)',
        if (exchange.address != null) 'Resolved-Address': exchange.address!.address,
      },
      requestBody: 'ntpdate -qu ${exchange.host}\n'
          '48-byte client packet, transmit timestamp = '
          '${exchange.startedAt.toUtc().toIso8601String()}',
    );

    final sample = exchange.sample;
    if (sample == null) {
      logger.failCall(
        id: id,
        error: exchange.error ?? 'SNTP exchange failed',
        duration: exchange.elapsed,
      );
      return;
    }

    logger.completeCall(
      id: id,
      statusCode: 200,
      responseHeaders: {
        'Stratum': '${sample.stratum}',
        'Round-Trip': '${sample.roundTrip.inMilliseconds}ms',
        'Server-Address': sample.address.address,
      },
      responseBody: 'server  = ${sample.serverUtc.toIso8601String()}\n'
          'device  = ${sample.measuredAt.toIso8601String()}\n'
          'offset  = ${sample.offset.inMilliseconds}ms\n'
          'rtt     = ${sample.roundTrip.inMilliseconds}ms\n'
          'stratum = ${sample.stratum}',
      duration: exchange.elapsed,
    );
  }
}
