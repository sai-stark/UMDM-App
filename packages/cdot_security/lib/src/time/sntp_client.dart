import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Seconds between the NTP epoch (1900-01-01) and the Unix epoch (1970-01-01).
const int _unixToNtpEra0 = 2208988800;

/// Unix seconds at the start of NTP era 1 (2036-02-07T06:28:16Z), when the
/// 32-bit seconds field wraps. A timestamp whose high bit is clear belongs to
/// that era, not to 1900 — see RFC 4330 §3.
const int _unixAtNtpEra1 = 2085978496;

/// LI = 0 (no warning), VN = 4, Mode = 3 (client). RFC 4330 §4.
const int _clientLiVnMode = 0x23;

/// An SNTP packet is 48 bytes; the optional authenticator that may follow is
/// not used here.
const int _packetBytes = 48;

// Field offsets within the packet.
const int _originateOffset = 24;
const int _receiveOffset = 32;
const int _transmitOffset = 40;

/// A time exchange with an NTP server refused to produce a usable sample.
class SntpException implements Exception {
  SntpException(this.message, {this.host});

  final String message;
  final String? host;

  @override
  String toString() =>
      host == null ? 'SntpException: $message' : 'SntpException($host): $message';
}

/// One completed SNTP round trip.
///
/// [offset] is the correction to apply to the device clock — `server ≈ device +
/// offset` — computed the standard way from the four timestamps, so the
/// network delay in each direction cancels out instead of being charged to the
/// device as skew.
class SntpSample {
  const SntpSample({
    required this.host,
    required this.address,
    required this.stratum,
    required this.offset,
    required this.roundTrip,
    required this.measuredAt,
  });

  /// Hostname that was queried, as configured.
  final String host;

  /// Address it resolved to. Worth logging: a host behind round-robin DNS can
  /// answer from a different server on every sync.
  final InternetAddress address;

  /// Distance from the reference clock (1 = a reference clock itself).
  final int stratum;

  /// server − device, corrected for round-trip delay.
  final Duration offset;

  /// Time the request spent on the wire, both directions. The residual error
  /// in [offset] is at most half of this.
  final Duration roundTrip;

  /// Device-clock instant [offset] was measured against.
  final DateTime measuredAt;

  /// Best estimate of the server's UTC time at [measuredAt].
  DateTime get serverUtc => measuredAt.add(offset);

  @override
  String toString() => 'SntpSample($host [${address.address}], stratum=$stratum, '
      'offset=${offset.inMilliseconds}ms, rtt=${roundTrip.inMilliseconds}ms)';
}

/// One attempted exchange, reported to an [SntpObserver] whether it succeeded
/// or not.
///
/// Exists because an SNTP query is UDP, not HTTP: no Dio interceptor can see
/// it, so a host that wants these round trips in its network log has to be
/// told about them explicitly.
class SntpExchange {
  const SntpExchange({
    required this.host,
    required this.port,
    required this.startedAt,
    required this.elapsed,
    this.address,
    this.sample,
    this.error,
  });

  final String host;
  final int port;

  /// Null when the failure happened before an address was resolved.
  final InternetAddress? address;

  /// Device-clock instant the attempt began.
  final DateTime startedAt;

  /// Wall time the attempt took, including DNS on the first one.
  final Duration elapsed;

  /// The sample, when the exchange produced one.
  final SntpSample? sample;

  /// Why it failed, when it did.
  final String? error;

  bool get succeeded => sample != null;

  /// `udp://host:port`, for logs that key on a URL.
  String get url => 'udp://$host:$port';
}

/// Notified of every SNTP attempt. Must not throw.
typedef SntpObserver = void Function(SntpExchange exchange);

/// A minimal SNTP client (RFC 4330) — the Dart equivalent of
/// `ntpdate -qu <host>`: query only, from an unprivileged source port, no
/// attempt to step or slew the system clock (which an unprivileged Android app
/// could not do anyway).
///
/// Exists because NTP is the one time source on this device that neither the
/// backend nor a proxy in front of it can influence, so it is the source the
/// DPoP `iat` claim should be stamped from whenever it is reachable.
class SntpClient {
  const SntpClient({this.onExchange});

  /// Told about every attempt, successful or not. See [SntpExchange].
  final SntpObserver? onExchange;

  /// Queries [host] and returns the sample it answered with.
  ///
  /// [timeout] is the budget for the whole exchange, DNS included. Every
  /// address [host] resolves to is tried in turn, so a host that publishes an
  /// unreachable AAAA alongside a working A record still succeeds.
  ///
  /// Throws [SntpException] when no address produced a valid reply.
  Future<SntpSample> query(
    String host, {
    int port = 123,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final elapsed = Stopwatch()..start();

    /// Reports one terminal outcome. [since] is where this attempt began on
    /// the shared stopwatch, so each address gets its own duration rather than
    /// the whole query's.
    void report(
      Duration since, {
      InternetAddress? address,
      SntpSample? sample,
      String? error,
    }) {
      final observer = onExchange;
      if (observer == null) return;
      observer(SntpExchange(
        host: host,
        port: port,
        address: address,
        startedAt: DateTime.now().subtract(elapsed.elapsed - since),
        elapsed: elapsed.elapsed - since,
        sample: sample,
        error: error,
      ),);
    }

    Duration remaining() {
      final left = timeout - elapsed.elapsed;
      // Never hand a non-positive timeout to the socket — that would abort the
      // attempt before the packet was even sent.
      return left > const Duration(milliseconds: 250)
          ? left
          : const Duration(milliseconds: 250);
    }

    /// Reports and rethrows, so every exit from this method is observed.
    Never fail(Duration since, String message, {InternetAddress? address}) {
      report(since, address: address, error: message);
      throw SntpException(message, host: host);
    }

    final List<InternetAddress> addresses;
    try {
      addresses = await InternetAddress.lookup(host).timeout(remaining());
    } on TimeoutException {
      fail(Duration.zero,
          'DNS lookup timed out after ${timeout.inMilliseconds}ms',);
    } catch (e) {
      fail(Duration.zero, 'DNS lookup failed: $e');
    }
    if (addresses.isEmpty) {
      fail(Duration.zero, 'DNS returned no addresses');
    }

    Object? lastError;
    for (final address in addresses) {
      final since = elapsed.elapsed;
      try {
        final sample = await _exchange(host, address, port, remaining());
        report(since, address: address, sample: sample);
        return sample;
      } on TimeoutException {
        lastError = 'no reply from ${address.address} within '
            '${timeout.inMilliseconds}ms';
        report(since, address: address, error: '$lastError');
      } catch (e) {
        lastError = e is SntpException ? e.message : '$e';
        report(since, address: address, error: '$lastError');
      }
    }
    throw SntpException('$lastError', host: host);
  }

  Future<SntpSample> _exchange(
    String host,
    InternetAddress address,
    int port,
    Duration timeout,
  ) async {
    final socket = await RawDatagramSocket.bind(
      address.type == InternetAddressType.IPv6
          ? InternetAddress.anyIPv6
          : InternetAddress.anyIPv4,
      0,
    );
    try {
      final request = Uint8List(_packetBytes);
      final out = ByteData.view(request.buffer);
      out.setUint8(0, _clientLiVnMode);

      // t1 — device clock when the request left. Also written into the packet
      // so the reply's originate timestamp can be matched against it: that is
      // what distinguishes the server's answer to *this* request from a stray
      // or spoofed datagram arriving on the same socket.
      final t1 = DateTime.now().toUtc();
      _writeTimestamp(out, _transmitOffset, t1);
      final originate = request.sublist(_transmitOffset, _transmitOffset + 8);

      final reply = Completer<Uint8List>();
      final subscription = socket.listen((event) {
        if (event != RawSocketEvent.read || reply.isCompleted) return;
        final datagram = socket.receive();
        if (datagram == null) return;
        if (datagram.address.address != address.address) return;
        if (datagram.data.length < _packetBytes) return;
        reply.complete(Uint8List.fromList(datagram.data));
      });

      try {
        final sent = socket.send(request, address, port);
        if (sent != _packetBytes) {
          throw SntpException('send to ${address.address}:$port wrote $sent of '
              '$_packetBytes bytes');
        }
        final data = await reply.future.timeout(timeout);
        // t4 — device clock when the reply landed.
        final t4 = DateTime.now().toUtc();
        return _parse(host, address, data,
            originate: originate, t1: t1, t4: t4,);
      } finally {
        await subscription.cancel();
      }
    } finally {
      socket.close();
    }
  }

  static SntpSample _parse(
    String host,
    InternetAddress address,
    Uint8List data, {
    required Uint8List originate,
    required DateTime t1,
    required DateTime t4,
  }) {
    final packet = ByteData.view(data.buffer, data.offsetInBytes, data.length);

    final leapIndicator = (data[0] >> 6) & 0x03;
    final mode = data[0] & 0x07;
    final stratum = data[1];

    if (mode != 4) {
      throw SntpException('reply is mode $mode, expected 4 (server)');
    }
    if (leapIndicator == 3) {
      throw SntpException('server is itself unsynchronised (leap indicator = alarm)');
    }
    if (stratum == 0) {
      // Stratum 0 is a kiss-o'-death: the reference id carries the reason as
      // four ASCII characters (RATE, DENY, RSTR…).
      final code = String.fromCharCodes(data.sublist(12, 16))
          .replaceAll(RegExp(r'[^\x20-\x7E]'), '');
      throw SntpException('kiss-o\'-death from server: "$code"');
    }
    if (stratum > 15) {
      throw SntpException('reply has reserved stratum $stratum');
    }

    // The server echoes our transmit timestamp back as its originate
    // timestamp. Anything else is an answer to a different request — a stray
    // datagram, or one injected by whoever is between us and the server.
    for (var i = 0; i < 8; i++) {
      if (data[_originateOffset + i] != originate[i]) {
        throw SntpException('originate timestamp does not match the request '
            '— reply is not an answer to this query');
      }
    }

    final t2 = _readTimestamp(packet, _receiveOffset);
    final t3 = _readTimestamp(packet, _transmitOffset);
    if (t3 == null) {
      throw SntpException('reply carries a zero transmit timestamp');
    }

    // Round-trip-corrected offset and delay (RFC 4330 §5):
    //   offset = ((t2 − t1) + (t3 − t4)) / 2
    //   delay  = (t4 − t1) − (t3 − t2)
    final receive = t2 ?? t3;
    final offsetMicros = (receive.difference(t1).inMicroseconds +
            t3.difference(t4).inMicroseconds) ~/
        2;
    final delayMicros = t4.difference(t1).inMicroseconds -
        t3.difference(receive).inMicroseconds;

    return SntpSample(
      host: host,
      address: address,
      stratum: stratum,
      offset: Duration(microseconds: offsetMicros),
      roundTrip: Duration(microseconds: delayMicros < 0 ? 0 : delayMicros),
      measuredAt: t4,
    );
  }

  /// Writes [time] into the 64-bit NTP timestamp field at [offset].
  static void _writeTimestamp(ByteData packet, int offset, DateTime time) {
    final micros = time.toUtc().microsecondsSinceEpoch;
    final seconds = (micros ~/ Duration.microsecondsPerSecond) + _unixToNtpEra0;
    final fraction =
        ((micros % Duration.microsecondsPerSecond) * 0x100000000) ~/
            Duration.microsecondsPerSecond;
    packet.setUint32(offset, seconds & 0xFFFFFFFF);
    packet.setUint32(offset + 4, fraction & 0xFFFFFFFF);
  }

  /// Reads the 64-bit NTP timestamp at [offset], or null when it is zero —
  /// which the protocol uses to mean "this field was never filled in".
  static DateTime? _readTimestamp(ByteData packet, int offset) {
    final seconds = packet.getUint32(offset);
    final fraction = packet.getUint32(offset + 4);
    if (seconds == 0 && fraction == 0) return null;

    // High bit set → era 0 (1900-based); clear → era 1, which begins in 2036.
    final unixSeconds = (seconds & 0x80000000) != 0
        ? seconds - _unixToNtpEra0
        : seconds + _unixAtNtpEra1;
    final micros = (fraction * Duration.microsecondsPerSecond) >> 32;
    return DateTime.fromMicrosecondsSinceEpoch(
      unixSeconds * Duration.microsecondsPerSecond + micros,
      isUtc: true,
    );
  }
}
