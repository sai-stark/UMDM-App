import 'dart:io' show HttpDate;

/// Tracks how far the device clock has drifted from the authorization
/// server's, so DPoP proofs can carry an `iat` the server will accept.
///
/// A DPoP proof is rejected when its `iat` falls outside the server's
/// acceptance window (Keycloak: a few seconds either side), and a device that
/// has never synced NTP — or sits in a different timezone with a wrong RTC —
/// drifts far enough to fail every request while looking perfectly correct
/// locally. Rather than trust the device, learn the truth from every response:
/// HTTP/1.1 requires a `Date` header (RFC 9110 §6.6.1), so every reply the
/// server sends is a free clock sample.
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

  Duration _offset = Duration.zero;
  DateTime? _syncedAt;
  String? _source;

  /// server ≈ device + [offset]. Zero until a `Date` header has been seen.
  Duration get offset => _offset;

  /// Whether a server `Date` has been observed this process.
  bool get isSynced => _syncedAt != null;

  /// Device-local time of the most recent successful sync.
  DateTime? get syncedAt => _syncedAt;

  /// Origin of the most recent sample, for logs (e.g. the request URL).
  String? get source => _source;

  /// Best estimate of the server's current UTC time.
  DateTime now() => DateTime.now().toUtc().add(_offset);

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
    _offset = serverTime.difference(DateTime.now().toUtc());
    _syncedAt = DateTime.now();
    _source = source;
    return true;
  }

  /// Forgets the sample. Exists for tests and for a session reset.
  void reset() {
    _offset = Duration.zero;
    _syncedAt = null;
    _source = null;
  }

  @override
  String toString() => isSynced
      ? 'ServerClock(offset=${_offset.inMilliseconds}ms, source=$_source)'
      : 'ServerClock(unsynced — using device clock)';
}
