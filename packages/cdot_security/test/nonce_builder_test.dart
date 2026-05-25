import 'dart:convert';

import 'package:cdot_security/cdot_security.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NonceBuilder', () {
    test('sha256(uuid||iso_utc), base64url no-pad, 43 chars', () {
      final ts = DateTime.utc(2026, 5, 5, 12, 30, 45);
      final agent = AgentUuid(id: 'agent-abc', issuedAt: ts);
      final builder = NonceBuilder(clock: () => ts);

      final n = builder.build(agent);

      final expectedInput = 'agent-abc||${ts.toIso8601String()}';
      final expected = base64Url
          .encode(sha256.convert(utf8.encode(expectedInput)).bytes)
          .replaceAll('=', '');

      expect(n.value, expected);
      expect(n.value.length, 43);
      expect(n.derivationInput, expectedInput);
      expect(n.agentUuid, agent.id);
      expect(n.timestamp, ts);
    });

    test('different agents at the same timestamp produce different nonces', () {
      final ts = DateTime.utc(2026, 5, 5);
      final builder = NonceBuilder(clock: () => ts);
      final a = builder.build(AgentUuid(id: 'agent-a', issuedAt: ts));
      final b = builder.build(AgentUuid(id: 'agent-b', issuedAt: ts));
      expect(a.value, isNot(b.value));
    });

    test('the same agent at different timestamps produces different nonces',
        () {
      final agent =
          AgentUuid(id: 'agent-x', issuedAt: DateTime.utc(2026, 5, 5));
      final a =
          NonceBuilder(clock: () => DateTime.utc(2026, 5, 5, 12, 0, 0))
              .build(agent);
      final b =
          NonceBuilder(clock: () => DateTime.utc(2026, 5, 5, 12, 0, 1))
              .build(agent);
      expect(a.value, isNot(b.value));
    });
  });
}
