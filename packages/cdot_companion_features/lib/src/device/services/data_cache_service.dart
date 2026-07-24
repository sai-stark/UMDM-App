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

  SharedPreferences? _prefs;

  Future<SharedPreferences?> get _sp async {
    if (_prefs != null) return _prefs;
    try {
      return _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('[DataCache] storage unavailable ($e) — caching disabled.');
      return null;
    }
  }

  /// Cached JSON for [key] when present and younger than [ttl]; null otherwise.
  Future<Map<String, dynamic>?> readFresh(String key, Duration ttl) async {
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
