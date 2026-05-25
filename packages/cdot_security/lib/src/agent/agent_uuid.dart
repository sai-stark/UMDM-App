import 'package:meta/meta.dart';

/// Short-lived agent identifier issued in Phase 3 of the handoff.
///
/// The 3-minute TTL is a server contract: the backend will reject any
/// `/api/v1/agent/handoff` whose `agent_uuid` was issued more than this long
/// ago. The app must regenerate (key + uuid + nonce + integrity token) if
/// the user backgrounds the app long enough for the timer to expire.
@immutable
class AgentUuid {
  const AgentUuid({
    required this.id,
    required this.issuedAt,
    this.ttl = defaultTtl,
  });

  /// Stable canonical id sent to the backend (e.g. `agent-<uuid4>`).
  final String id;

  /// Wall-clock instant the id was minted.
  final DateTime issuedAt;

  /// How long the id is valid. Default mirrors the 3-minute server TTL.
  final Duration ttl;

  static const Duration defaultTtl = Duration(minutes: 3);

  Duration remaining(DateTime now) {
    final elapsed = now.difference(issuedAt);
    final left = ttl - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  bool isExpired(DateTime now) => remaining(now) == Duration.zero;

  @override
  bool operator ==(Object other) =>
      other is AgentUuid &&
      other.id == id &&
      other.issuedAt == issuedAt &&
      other.ttl == ttl;

  @override
  int get hashCode => Object.hash(id, issuedAt, ttl);

  @override
  String toString() =>
      'AgentUuid(id:$id, issuedAt:${issuedAt.toIso8601String()}, ttl:${ttl.inSeconds}s)';
}
