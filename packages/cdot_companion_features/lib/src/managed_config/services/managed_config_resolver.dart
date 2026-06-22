import '../models/app_config_entry.dart';

/// Pure-Dart wildcard resolver.
///
/// Walks a nested [Map] (mirroring the Android Bundle structure) and replaces
/// every wildcard token (e.g. `$USER_EMAIL`) with its real value from
/// [UserAttributes.toTokenMap].
///
/// Supported value types:
///   • [String]          — wildcard tokens replaced inline
///   • [Map]             — recursed into (nested Bundle)
///   • [List]            — each element recursed if it is a [Map]
///   • bool / int / double — copied as-is
class ManagedConfigResolver {
  const ManagedConfigResolver();

  /// Resolves all wildcards in [rawConfig] using [attributes] and returns
  /// the fully resolved config map ready to be pushed back to the device.
  Map<String, dynamic> resolve(
    Map<String, dynamic> rawConfig,
    UserAttributes attributes,
  ) {
    final tokens = attributes.toTokenMap();
    return _resolveMap(rawConfig, tokens);
  }

  // ── private helpers ────────────────────────────────────────────────────────

  Map<String, dynamic> _resolveMap(
    Map<String, dynamic> map,
    Map<String, String> tokens,
  ) {
    return map.map((key, value) => MapEntry(key, _resolveValue(value, tokens)));
  }

  dynamic _resolveValue(dynamic value, Map<String, String> tokens) {
    if (value is String) {
      return _substituteTokens(value, tokens);
    } else if (value is Map<String, dynamic>) {
      return _resolveMap(value, tokens);
    } else if (value is List) {
      return value.map((item) {
        if (item is Map<String, dynamic>) return _resolveMap(item, tokens);
        if (item is String) return _substituteTokens(item, tokens);
        return item;
      }).toList();
    }
    // bool, int, double, etc. — copy as-is.
    return value;
  }

  String _substituteTokens(String value, Map<String, String> tokens) {
    var result = value;
    for (final entry in tokens.entries) {
      result = result.replaceAll(entry.key, entry.value);
    }
    return result;
  }

  /// Returns true if [config] still contains any unresolved `$TOKEN` strings.
  bool hasUnresolvedTokens(Map<String, dynamic> config) {
    return _containsTokens(config);
  }

  bool _containsTokens(dynamic value) {
    if (value is String) return value.contains(RegExp(r'\$[A-Z_]+'));
    if (value is Map) return value.values.any(_containsTokens);
    if (value is List) return value.any(_containsTokens);
    return false;
  }
}
