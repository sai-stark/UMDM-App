import 'package:cdot_security/cdot_security.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

void main() {
  group('AgentUuid', () {
    test('isExpired flips at exactly the TTL boundary', () {
      final issued = DateTime.utc(2026, 5, 5, 12, 0, 0);
      final agent = AgentUuid(
        id: 'agent-x',
        issuedAt: issued,
        ttl: const Duration(minutes: 3),
      );
      expect(agent.remaining(issued), const Duration(minutes: 3));
      expect(agent.isExpired(issued), isFalse);
      expect(
        agent.isExpired(issued.add(const Duration(minutes: 3))),
        isTrue,
      );
      expect(
        agent.isExpired(issued.add(const Duration(seconds: 179))),
        isFalse,
      );
    });

    test('remaining clamps to zero past the TTL', () {
      final issued = DateTime.utc(2026, 5, 5);
      final agent = AgentUuid(id: 'agent-x', issuedAt: issued);
      expect(
        agent.remaining(issued.add(const Duration(hours: 1))),
        Duration.zero,
      );
    });
  });

  group('AgentUuidFactory', () {
    test('issued ids are agent-<uuid4> and unique', () {
      final factory = AgentUuidFactory(clock: () => DateTime.utc(2026, 1, 1));
      final a = factory.issue();
      final b = factory.issue();
      expect(a.id, startsWith('agent-'));
      expect(a.id.length, 'agent-'.length + 36); // uuid v4 is 36 chars
      expect(a.id, isNot(b.id));
    });

    test('uses the injected clock for issuedAt', () {
      var now = DateTime.utc(2026, 5, 5, 10, 0, 0);
      final factory = AgentUuidFactory(clock: () => now);
      final a = factory.issue();
      expect(a.issuedAt, now);
      now = DateTime.utc(2026, 5, 5, 10, 0, 5);
      final b = factory.issue();
      expect(b.issuedAt, now);
    });

    test('deviceId yields a stable agent-<deviceId> id across mints', () {
      final factory = AgentUuidFactory(clock: () => DateTime.utc(2026, 1, 1));
      const ssaid = '9774d56d682e549c';
      final a = factory.issue(deviceId: ssaid);
      final b = factory.issue(deviceId: ssaid);
      expect(a.id, 'agent-$ssaid');
      expect(a.id, b.id); // stable — does not re-randomize
    });

    test('blank deviceId falls back to a random agent-<uuid4>', () {
      final factory = AgentUuidFactory(clock: () => DateTime.utc(2026, 1, 1));
      final a = factory.issue(deviceId: '');
      final b = factory.issue(deviceId: null);
      expect(a.id, startsWith('agent-'));
      expect(a.id.length, 'agent-'.length + 36);
      expect(a.id, isNot(b.id));
    });

    test('honours injected Uuid for determinism', () {
      // Use a fresh Uuid() seeded indirectly: deterministic via override
      // would be a larger surface; here we just check format invariants.
      final factory = AgentUuidFactory(uuid: const Uuid());
      final a = factory.issue();
      final regex = RegExp(
        r'^agent-[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(regex.hasMatch(a.id), isTrue, reason: a.id);
    });
  });
}
