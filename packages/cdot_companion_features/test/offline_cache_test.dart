import 'dart:convert';

import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reports whatever the test asks it to, without touching the platform.
class _FakeConnectivity extends ConnectivityService {
  _FakeConnectivity({required this.online});

  final bool online;

  @override
  Future<bool> isOnline() async => online;
}

/// A container whose managed config resolves without a platform channel.
ProviderContainer _container() => ProviderContainer(
      overrides: [
        mdmConfigProvider.overrideWith((ref) async => AppConfig.defaults()),
      ],
    );

/// A device summary as the console returns it, trimmed to the fields the
/// assertions read.
const _summaryJson = <String, dynamic>{
  'id': 'dev-uuid-1',
  'serialNo': 'CDOT-0001',
  'status': 'ONLINE',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final realConnectivity = ConnectivityService.instance;

  /// Puts [values] on "disk" and points the cache singleton at them. The
  /// singleton holds its `SharedPreferences` handle for the life of the
  /// process, so it has to be dropped whenever the mock store is replaced.
  void givenStorage(Map<String, Object> values) {
    SharedPreferences.setMockInitialValues(values);
    DataCacheService.instance.resetHandleForTest();
  }

  setUp(() {
    givenStorage(<String, Object>{});
    // A cold start: nothing in memory, the way the process comes up after the
    // app is swiped away from recents.
    PayloadService.resetSession();
  });

  tearDown(() => ConnectivityService.instance = realConnectivity);

  group('DataCacheService device id', () {
    test('survives a round trip', () async {
      expect(await DataCacheService.instance.lastKnownDeviceId(), isNull);
      await DataCacheService.instance.rememberDeviceId('dev-uuid-1');
      expect(
        await DataCacheService.instance.lastKnownDeviceId(),
        'dev-uuid-1',
      );
    });

    test('is dropped by clear, so an unenrolled device keeps nothing',
        () async {
      await DataCacheService.instance.rememberDeviceId('dev-uuid-1');
      await DataCacheService.instance.clear();
      expect(await DataCacheService.instance.lastKnownDeviceId(), isNull);
    });

    test('an empty id is not stored over a good one', () async {
      await DataCacheService.instance.rememberDeviceId('dev-uuid-1');
      await DataCacheService.instance.rememberDeviceId('');
      expect(
        await DataCacheService.instance.lastKnownDeviceId(),
        'dev-uuid-1',
      );
    });
  });

  group('cold start with no network', () {
    // The bug this covers: the device id lived only in PayloadService's static
    // field, so killing the app lost it. Every cache entry is filed under
    // `cache::<kind>::<deviceId>`, so with no id there was no key to read, and
    // the provider threw "offline" before any cache lookup happened. The user
    // saw "no internet" on a device holding a full copy of the last sync.
    test('resolves the remembered device id instead of throwing offline',
        () async {
      givenStorage(<String, Object>{'cache::device_id': 'dev-uuid-1'});
      ConnectivityService.instance = _FakeConnectivity(online: false);

      final container = _container();
      addTearDown(container.dispose);

      expect(
        await container.read(resolvedDeviceIdProvider.future),
        'dev-uuid-1',
      );
    });

    test('serves the stale summary with its last-synced stamp', () async {
      final syncedAt = DateTime.now().subtract(const Duration(hours: 9));
      givenStorage(<String, Object>{
        'cache::device_id': 'dev-uuid-1',
        'cache::summary::dev-uuid-1': jsonEncode(_summaryJson),
        'cache::summary::dev-uuid-1::ts': syncedAt.millisecondsSinceEpoch,
        'cache::last_synced': syncedAt.millisecondsSinceEpoch,
      });
      ConnectivityService.instance = _FakeConnectivity(online: false);

      final container = _container();
      addTearDown(container.dispose);

      final summary = await container.read(deviceSummaryProvider.future);
      expect(summary.id, 'dev-uuid-1');
      expect(summary.serialNo, 'CDOT-0001');

      // Home reads this to say how old the data is. Without it the screen would
      // be showing yesterday's device as though it were current.
      final lastSynced = await DataCacheService.instance.lastSynced();
      expect(lastSynced, isNotNull);
      expect(
        lastSynced!.difference(syncedAt).abs(),
        lessThan(const Duration(seconds: 1)),
      );
    });

    // Retry used to be a no-op on exactly the screen that offers it.
    // `resolvedDeviceIdProvider` only watches the handshake on the online
    // branch, and a `ref.watch` a build never reached creates no dependency,
    // so invalidating the handshake after an offline load had nothing to
    // cascade through. The user reconnected, pressed Retry, and got the same
    // "no internet" back.
    testWidgets('retry re-runs the chain after a load that started offline',
        (tester) async {
      givenStorage(<String, Object>{});
      ConnectivityService.instance = _FakeConnectivity(online: false);

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mdmConfigProvider.overrideWith((ref) async => AppConfig.defaults()),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Consumer)),
      );

      await expectLater(
        container.read(resolvedDeviceIdProvider.future),
        throwsA(isA<NetworkUnavailableException>()),
      );

      // The world changes: the device now has an id it can key its cache on.
      await DataCacheService.instance.rememberDeviceId('dev-uuid-1');

      await retryDeviceData(capturedRef);
      await tester.pump();

      expect(
        await container.read(resolvedDeviceIdProvider.future),
        'dev-uuid-1',
        reason: 'Retry has to rebuild the chain, not re-await its old failure',
      );
    });

    test('still reports offline when this device never resolved an id',
        () async {
      ConnectivityService.instance = _FakeConnectivity(online: false);

      final container = _container();
      addTearDown(container.dispose);

      await expectLater(
        container.read(resolvedDeviceIdProvider.future),
        throwsA(
          isA<NetworkUnavailableException>()
              .having((e) => e.kind, 'kind', NetworkFailureKind.offline),
        ),
      );
    });
  });
}
