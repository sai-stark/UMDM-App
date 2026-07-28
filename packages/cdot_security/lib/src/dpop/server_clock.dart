import 'dart:io' show HttpDate;

/// Where a clock sample came from, ordered by how much it is trusted.
///
/// The ordering is what keeps a good sample from being quietly demoted: an
/// NTP exchange is round-trip corrected and comes from a server neither the
/// backend nor a proxy in front of it controls, so a whole-second `Date`
/// header seen minutes later must not overwrite it. See
/// [ServerClock.learnFromInstant].
enum ClockSource {
  /// No sample taken — the device's own clock is being used as-is.
  device(0),

  /// A response `Date` header (RFC 9110 §6.6.1). Free with every reply, but
  /// whole-second and uncorrected for network delay.
  httpDate(1),

  /// The backend's time endpoint. Millisecond resolution, one round trip.
  timeApi(2),

  /// An SNTP exchange with an NTP server. Millisecond resolution, corrected
  /// for round-trip delay.
  ntp(3);

  const ClockSource(this.precedence);

  /// Higher wins. See [ServerClock.learnFromInstant].
  final int precedence;
}

/// Tracks how far the device clock has drifted from the authorization
/// server's, so DPoP proofs can carry an `iat` the server will accept.
///
/// A DPoP proof is rejected when its `iat` falls outside the server's
/// acceptance window (Keycloak: a few seconds either side), and a device that
/// has never synced NTP — or sits in a different timezone with a wrong RTC —
/// drifts far enough to fail every request while looking perfectly correct
/// locally. Rather than trust the device, learn the truth from elsewhere:
/// an NTP exchange or the backend's time endpoint when one is reachable (see
/// `TimeSyncService`), and otherwise from any response at all — HTTP/1.1
/// requires a `Date` header (RFC 9110 §6.6.1), so every reply the server sends
/// is a free clock sample. [ClockSource] orders those against each other.
///
/// The offset is deliberately process-lifetime only. It is a correction for
/// the *current* drift, and persisting a stale one across a reboot — after
/// which the device may well have synced — would reintroduce the very skew it
/// exists to remove.
class ServerClock {
  ServerClock._();

  /// Shared instance. DPoP proofs are signed from several call sites against
  /// the same server, so the sample one of them observes must correct them
  /// all.
  static final ServerClock instance = ServerClock._();

  /// How long a sample keeps a lower-precedence one from replacing it. Beyond
  /// this the older sample is assumed to have drifted, and anything current
  /// beats it.
  static const Duration sampleTtl = Duration(minutes: 15);

  Duration _offset = Duration.zero;
  DateTime? _syncedAt;
  String? _source;
  ClockSource _sourceKind = ClockSource.device;
  Duration? _roundTrip;

  /// server ≈ device + [offset]. Zero until a sample has been taken.
  Duration get offset => _offset;

  /// Whether any sample has been taken this process.
  bool get isSynced => _syncedAt != null;

  /// Device-local time of the most recent successful sync.
  DateTime? get syncedAt => _syncedAt;

  /// Origin of the most recent sample, for logs (e.g. the request URL or the
  /// NTP host).
  String? get source => _source;

  /// Which kind of source the current sample came from.
  ClockSource get sourceKind => _sourceKind;

  /// Round-trip delay of the current sample, when the source measured one.
  /// The residual error in [offset] is at most half of this.
  Duration? get roundTrip => _roundTrip;

  /// Best estimate of the server's current UTC time.
  DateTime now() => DateTime.now().toUtc().add(_offset);

  /// Whether the held sample came from [minimum] or better and is younger than
  /// [maxAge] — i.e. whether re-syncing would tell us anything new.
  bool isFreshFrom(ClockSource minimum, Duration maxAge) {
    final at = _syncedAt;
    if (at == null) return false;
    if (_sourceKind.precedence < minimum.precedence) return false;
    return DateTime.now().difference(at) < maxAge;
  }

  /// Learns the offset from an absolute instant reported by [source].
  ///
  /// [measuredAt] is the device-clock instant [serverUtc] corresponds to,
  /// which for a round trip is when the reply landed, not when it was sent.
  /// It defaults to now — correct for a sample taken immediately before the
  /// call, and slightly pessimistic otherwise.
  ///
  /// A sample is refused when a strictly better source is still current (see
  /// [sampleTtl]), so the `Date` header on every subsequent response cannot
  /// undo a good NTP sync. Returns true when the sample was taken.
  ///
  /// [force] overrides that ordering, for the one case where the ordering is
  /// demonstrably wrong: the server has refused a proof stamped from the
  /// better-ranked source, so whatever that source says, it is not the frame
  /// the server judges `iat` in.
  bool learnFromInstant(
    DateTime serverUtc, {
    required ClockSource source,
    String? detail,
    Duration? roundTrip,
    DateTime? measuredAt,
    bool force = false,
  }) {
    // The device clock is the absence of a sample, not a sample.
    if (source == ClockSource.device) return false;

    if (!force &&
        isFreshFrom(source, sampleTtl) &&
        _sourceKind.precedence > source.precedence) {
      return false;
    }

    final at = (measuredAt ?? DateTime.now()).toUtc();
    _offset = serverUtc.toUtc().difference(at);
    _syncedAt = DateTime.now();
    _source = detail;
    _sourceKind = source;
    _roundTrip = roundTrip;
    return true;
  }

  /// Learns the offset from an HTTP `Date` header.
  ///
  /// The header is generated when the response is written, so by the time it
  /// is parsed here the true offset is smaller than measured by roughly the
  /// downstream latency — a sub-second error against an acceptance window of
  /// seconds, so it is not worth correcting for.
  ///
  /// Returns true when a sample was taken.
  bool learnFrom(String? httpDateHeader, {String? source}) {
    if (httpDateHeader == null || httpDateHeader.isEmpty) return false;
    final DateTime serverTime;
    try {
      serverTime = HttpDate.parse(httpDateHeader);
    } catch (_) {
      // HttpDate.parse throws HttpException, not FormatException. A proxy
      // emitting a malformed Date must not take down the request it rode in
      // on — fall back to the device clock.
      return false;
    }
    return learnFromInstant(
      serverTime,
      source: ClockSource.httpDate,
      detail: source,
    );
  }

  /// Forgets the sample. Exists for tests and for a session reset.
  void reset() {
    _offset = Duration.zero;
    _syncedAt = null;
    _source = null;
    _sourceKind = ClockSource.device;
    _roundTrip = null;
  }

  @override
  String toString() => isSynced
      ? 'ServerClock(offset=${_offset.inMilliseconds}ms, '
          'source=${_sourceKind.name}${_source == null ? "" : " $_source"})'
      : 'ServerClock(unsynced — using device clock)';
}
