import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists fetched console data (device summary, profile, applications) to
/// device storage so screens don't re-hit the network on every visit.
///
/// Each entry is a JSON blob plus a write timestamp. [readFresh] returns it
/// only while it is younger than the caller's TTL (the `sync_interval_sec`
/// config); [readStale] returns it at any age as an offline fallback. A single
/// [lastSynced] timestamp tracks the most recent successful write across all
/// entries, for display in Settings.
///
/// All calls degrade gracefully: if SharedPreferences is unavailable (e.g. in a
/// unit test with no platform channel) reads return null and writes no-op, so
/// callers simply fall back to the live network path.
class DataCacheService {
  DataCacheService._();
  static final DataCacheService instance = DataCacheService._();

  static const String _tsSuffix = '::ts';
  static const String _lastSyncedKey = 'cache::last_synced';
  static const String _deviceIdKey = 'cache::device_id';

  SharedPreferences? _prefs;

  /// Keys whose next [readFresh] is answered as a miss. Populated by
  /// [bypassFreshOnce] and consumed one key per read.
  final Set<String> _bypassFresh = <String>{};

  Future<SharedPreferences?> get _sp async {
    if (_prefs != null) return _prefs;
    try {
      return _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('[DataCache] storage unavailable ($e) — caching disabled.');
      return null;
    }
  }

  /// Makes the next [readFresh] for every currently cached key report a miss,
  /// so a refresh the user explicitly asked for reaches the network instead of
  /// being handed an entry that is still inside its TTL.
  ///
  /// The stored entries are deliberately left in place: a refresh that fails
  /// again can still fall back to [readStale] rather than leaving the screen
  /// with nothing. The bypass is consumed by the read that follows it, one key
  /// at a time, so the background polling loop keeps its cache.
  Future<void> bypassFreshOnce() async {
    final sp = await _sp;
    if (sp == null) return;
    _bypassFresh.addAll(
      sp.getKeys().where(
            (k) =>
                k.startsWith('cache::') &&
                k != _lastSyncedKey &&
                !k.endsWith(_tsSuffix),
          ),
    );
    debugPrint(
      '[DataCache] fresh-read bypass armed for ${_bypassFresh.length} key(s).',
    );
  }

  /// Cached JSON for [key] when present and younger than [ttl]; null otherwise.
  Future<Map<String, dynamic>?> readFresh(String key, Duration ttl) async {
    if (_bypassFresh.remove(key)) {
      debugPrint(
          '[DataCache] "$key" fresh read bypassed — user asked to refresh.');
      return null;
    }
    final sp = await _sp;
    if (sp == null) return null;
    final writtenAt = sp.getInt('$key$_tsSuffix');
    if (writtenAt == null) return null;
    final age = DateTime.now().millisecondsSinceEpoch - writtenAt;
    if (age < 0 || age > ttl.inMilliseconds) return null;
    return _decode(sp.getString(key));
  }

  /// Cached JSON for [key] regardless of age, or null when nothing is stored.
  Future<Map<String, dynamic>?> readStale(String key) async {
    final sp = await _sp;
    if (sp == null) return null;
    return _decode(sp.getString(key));
  }

  /// Stores [json] for [key] and bumps the global [lastSynced] timestamp.
  Future<void> write(String key, Map<String, dynamic> json) async {
    final sp = await _sp;
    if (sp == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      await sp.setString(key, jsonEncode(json));
      await sp.setInt('$key$_tsSuffix', now);
      await sp.setInt(_lastSyncedKey, now);
    } catch (e) {
      debugPrint('[DataCache] write failed for "$key": $e');
    }
  }

  /// Drops every cached console response and the last-synced stamp.
  ///
  /// Used on unenroll: once the device is no longer managed, keeping its
  /// profile, applications and summary on disk is residual data about a
  /// relationship that has ended — and it would be served straight back to
  /// whoever enrolls next.
  Future<void> clear() async {
    final sp = await _sp;
    if (sp == null) return;
    final keys = sp.getKeys().where((k) => k.startsWith('cache::')).toList();
    for (final key in keys) {
      await sp.remove(key);
    }
    _bypassFresh.clear();
    debugPrint('[DataCache] cleared ${keys.length} key(s).');
  }

  /// Drops the cached [SharedPreferences] handle so the next call re-reads it.
  ///
  /// Only needed in tests: `setMockInitialValues` swaps the store out from under
  /// a handle this singleton would otherwise hold for the life of the process.
  @visibleForTesting
  void resetHandleForTest() => _prefs = null;

  /// Stores the backend device UUID this cache is keyed on.
  ///
  /// Every entry here is filed under `cache::<kind>::<deviceId>`, and the id
  /// itself only ever lived in [PayloadService] as a static field, which the
  /// process loses when the app is killed. That made the whole cache
  /// unreachable on a cold start: with no id there is no key to look under, so
  /// an offline launch reported "no internet" while a complete copy of the last
  /// sync sat on disk.
  ///
  /// Filed under the `cache::` prefix on purpose, so [clear] drops it on
  /// unenroll along with everything it keys.
  Future<void> rememberDeviceId(String deviceId) async {
    final sp = await _sp;
    if (sp == null || deviceId.isEmpty) return;
    if (sp.getString(_deviceIdKey) == deviceId) return;
    try {
      await sp.setString(_deviceIdKey, deviceId);
      debugPrint('[DataCache] device id remembered for offline starts.');
    } catch (e) {
      debugPrint('[DataCache] could not store device id: $e');
    }
  }

  /// The device UUID from the last session, or null if none was ever stored.
  Future<String?> lastKnownDeviceId() async {
    final sp = await _sp;
    final id = sp?.getString(_deviceIdKey);
    return (id == null || id.isEmpty) ? null : id;
  }

  /// When the app last successfully fetched and stored any console data.
  Future<DateTime?> lastSynced() async {
    final sp = await _sp;
    final ts = sp?.getInt(_lastSyncedKey);
    return ts == null ? null : DateTime.fromMillisecondsSinceEpoch(ts);
  }

  Map<String, dynamic>? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (e) {
      debugPrint('[DataCache] decode failed: $e');
    }
    return null;
  }
}
