import 'package:uuid/uuid.dart';

import 'agent_uuid.dart';

/// Mints fresh [AgentUuid]s. Time and entropy are injectable so callers can
/// drive deterministic tests.
class AgentUuidFactory {
  AgentUuidFactory({
    DateTime Function()? clock,
    Uuid? uuid,
  })  : _clock = clock ?? DateTime.now,
        _uuid = uuid ?? const Uuid();

  final DateTime Function() _clock;
  final Uuid _uuid;

  /// Format: `agent-<uuid4>` (39 chars). The `agent-` prefix matches the
  /// diagram's `agent-789` notation and makes the id grep-friendly across
  /// the wire. Backend may pin a different format later — change here only.
  AgentUuid issue({Duration ttl = AgentUuid.defaultTtl}) {
    return AgentUuid(
      id: 'agent-${_uuid.v4()}',
      issuedAt: _clock(),
      ttl: ttl,
    );
  }
}
