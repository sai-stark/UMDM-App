import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';

import '../agent/agent_id.dart';

/// Result of nonce computation. Carries the inputs alongside the digest so
/// callers can log/replay the derivation when something goes wrong on the
/// integrity-verification side.
@immutable
class IntegrityNonce {
  const IntegrityNonce({
    required this.value,
    required this.agentId,
    required this.timestamp,
  });

  /// `base64url(sha256(agentId || iso8601_utc))`, no padding (43 chars).
  final String value;
  final String agentId;
  final DateTime timestamp;

  String get derivationInput =>
      '$agentId||${timestamp.toUtc().toIso8601String()}';

  @override
  String toString() => 'IntegrityNonce(value:$value, '
      'input:"$derivationInput")';
}

/// Builds the nonce that the Play Integrity request will be bound to
/// (Phase 4 of the handoff). The same value is later replayed by the
/// backend when it verifies the integrity token, so the input format must
/// stay stable.
class NonceBuilder {
  NonceBuilder({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  IntegrityNonce build(AgentId agent) {
    final ts = _clock().toUtc();
    final input = '${agent.id}||${ts.toIso8601String()}';
    final digest = sha256.convert(utf8.encode(input));
    final value = base64Url.encode(digest.bytes).replaceAll('=', '');
    return IntegrityNonce(value: value, agentId: agent.id, timestamp: ts);
  }
}
