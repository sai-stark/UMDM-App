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

  /// Mints an [AgentUuid]. The `agent-` prefix matches the diagram's
  /// `agent-789` notation and makes the id grep-friendly across the wire.
  /// Backend may pin a different format later — change here only.
  ///
  /// When [deviceId] is supplied (e.g. the Android SSAID) the id is stable and
  /// device-scoped — `agent-<deviceId>` — so it survives uninstall/reinstall.
  /// Otherwise it falls back to `agent-<uuid4>`, a fresh random id per call.
  /// Either way [issuedAt] is refreshed so the 3-minute handoff TTL still holds.
  AgentUuid issue({String? deviceId, Duration ttl = AgentUuid.defaultTtl}) {
    final suffix =
        (deviceId != null && deviceId.isNotEmpty) ? deviceId : _uuid.v4();
    return AgentUuid(
      id: 'agent-$suffix',
      issuedAt: _clock(),
      ttl: ttl,
    );
  }
}
