import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reports whatever the test asks it to, without touching the platform.
class _FakeConnectivity extends ConnectivityService {
  _FakeConnectivity({required this.online});

  final bool online;

  @override
  Future<bool> isOnline() async => online;
}

/// Loads the real `AppLocalizations` for [locale] so the assertions run against
/// shipped copy rather than a stand-in.
Future<AppLocalizations> _l10n(String locale) =>
    AppLocalizations.delegate.load(Locale(locale));

void main() {
  final realConnectivity = ConnectivityService.instance;

  tearDown(() => ConnectivityService.instance = realConnectivity);

  group('ConnectivityService', () {
    test('fails open when the platform channel is unavailable', () async {
      // No plugin is registered under `flutter test`, so `checkConnectivity`
      // throws. A working device must never be blocked by the check itself.
      expect(await ConnectivityService().isOnline(), isTrue);
    });

    test('ensureOnline throws offline rather than letting a call proceed',
        () async {
      await expectLater(
        _FakeConnectivity(online: false).ensureOnline('GET /whatever'),
        throwsA(
          isA<NetworkUnavailableException>()
              .having((e) => e.kind, 'kind', NetworkFailureKind.offline),
        ),
      );
    });

    test('ensureOnline lets the call through when a network path exists',
        () async {
      await expectLater(
        _FakeConnectivity(online: true).ensureOnline('GET /whatever'),
        completes,
      );
    });
  });

  group('UembApiClient', () {
    test('refuses offline without spending a connect timeout', () async {
      ConnectivityService.instance = _FakeConnectivity(online: false);
      final client = UembApiClient(AppConfig.defaults());

      final watch = Stopwatch()..start();
      await expectLater(
        client.getDetailedDeviceSummary('device-1'),
        throwsA(
          isA<NetworkUnavailableException>()
              .having((e) => e.kind, 'kind', NetworkFailureKind.offline),
        ),
      );
      watch.stop();

      // The default `http_timeout_sec` is measured in seconds; failing fast is
      // the whole point, so hold the check to a fraction of it.
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('maps a Dio timeout to a timeout error, not a raw Dio message',
        () async {
      ConnectivityService.instance = _FakeConnectivity(online: true);
      final client = UembApiClient(AppConfig.defaults());

      for (final type in const [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final translated = await client.translateDioError(
          DioException(
            requestOptions: RequestOptions(path: '/detailed-device-summary'),
            type: type,
          ),
        );
        expect(
          translated,
          isA<NetworkUnavailableException>().having(
              (e) => e.kind, 'kind for $type', NetworkFailureKind.timedOut),
        );
      }
    });

    test('reports a mid-request network drop as offline', () async {
      ConnectivityService.instance = _FakeConnectivity(online: false);
      final client = UembApiClient(AppConfig.defaults());

      final translated = await client.translateDioError(
        DioException(
          requestOptions: RequestOptions(path: '/detailed-device-summary'),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(
        translated,
        isA<NetworkUnavailableException>()
            .having((e) => e.kind, 'kind', NetworkFailureKind.offline),
      );
    });

    test('keeps server detail for a connection error while still online',
        () async {
      ConnectivityService.instance = _FakeConnectivity(online: true);
      final client = UembApiClient(AppConfig.defaults());

      final translated = await client.translateDioError(
        DioException(
          requestOptions: RequestOptions(path: '/detailed-device-summary'),
          type: DioExceptionType.connectionError,
          message: 'Connection refused',
        ),
      );
      expect(translated, isA<UembApiException>());
      expect((translated as UembApiException).message, 'Connection refused');
    });
  });

  group('ErrorPresentation', () {
    testWidgets('offline copy tells the user to connect, in both locales',
        (tester) async {
      final en = await _l10n('en');
      final offline = ErrorPresentation.of(
        en,
        NetworkUnavailableException.offline,
        'Could not load device info',
      );
      expect(offline.title, en.errorOfflineTitle);
      expect(offline.message, en.errorOfflineMessage);
      // The whole point of the message is the instruction, not the diagnosis.
      expect(offline.message.toLowerCase(), contains('connect'));

      final hi = await _l10n('hi');
      final offlineHi = ErrorPresentation.of(
        hi,
        NetworkUnavailableException.offline,
        'Could not load device info',
      );
      expect(offlineHi.title, hi.errorOfflineTitle);
      expect(offlineHi.title, isNot(en.errorOfflineTitle));
    });

    testWidgets('a timeout reads differently from being offline',
        (tester) async {
      final en = await _l10n('en');
      final timedOut = ErrorPresentation.of(
        en,
        NetworkUnavailableException.timedOut,
        'Could not load device info',
      );
      expect(timedOut.title, en.errorTimeoutTitle);
      expect(timedOut.title, isNot(en.errorOfflineTitle));
    });

    testWidgets('an identity error keeps its own headline', (tester) async {
      final en = await _l10n('en');
      final identity = ErrorPresentation.of(
        en,
        DeviceIdentityException.noDeviceId,
        'Could not load device info',
      );
      expect(identity.title, DeviceIdentityException.noDeviceId.title);
      expect(identity.message, DeviceIdentityException.noDeviceId.message);
    });

    testWidgets('anything else falls back to the screen headline',
        (tester) async {
      final en = await _l10n('en');
      final other = ErrorPresentation.of(
        en,
        const UembApiException('HTTP 500', statusCode: 500),
        'Could not load device info',
      );
      expect(other.title, 'Could not load device info');
    });

    testWidgets('renders the offline copy in an error view', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: kSupportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: ErrorPresentation.view(
                context.l10n,
                NetworkUnavailableException.offline,
                fallbackTitle: context.l10n.deviceErrorTitle,
                onRetry: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final en = await _l10n('en');
      expect(find.text(en.errorOfflineTitle), findsOneWidget);
      expect(find.text(en.errorOfflineMessage), findsOneWidget);
      expect(find.text(en.actionRetry), findsOneWidget);
    });

    // Being offline is a fact about the room, not a fault of the device.
    // Painting it in the danger colour spends alarm on the one screen where
    // the user most needs to trust that red means something.
    test('offline is stated calmly; a real failure is not', () async {
      final en = await _l10n('en');

      final offline = ErrorPresentation.of(
        en,
        NetworkUnavailableException.offline,
        'unused',
      );
      expect(offline.tone, AppStatusTone.neutral);
      expect(offline.icon, isNot(Icons.error_outline_rounded));

      final timedOut = ErrorPresentation.of(
        en,
        NetworkUnavailableException.timedOut,
        'unused',
      );
      expect(timedOut.tone, AppStatusTone.warning);

      final broken = ErrorPresentation.of(
        en,
        const UembApiException('HTTP 500', statusCode: 500),
        'Could not load device info',
      );
      expect(broken.tone, AppStatusTone.danger);
    });

    // Home framed its error inside a ListView behind a spacer of 20% of the
    // screen height while the record screens centred theirs. Same message,
    // different place, depending on the tab.
    testWidgets('every screen frames the state with the same widget',
        (tester) async {
      for (final state in <Widget>[
        const AppErrorView(title: 'Failed', message: 'Body'),
        const AppEmptyState(title: 'Nothing', message: 'Body'),
      ]) {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: state)));
        expect(find.byType(AppPageState), findsOneWidget);
        // Scrollable, so a RefreshIndicator around it still answers a pull.
        expect(
          find.descendant(
            of: find.byType(AppPageState),
            matching: find.byType(Scrollable),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('the state survives a landscape phone without overflowing',
        (tester) async {
      tester.view.physicalSize = const Size(740, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppErrorView(
              title: 'No internet connection',
              message: 'Connect to Wi-Fi or mobile data, then try again.',
              onRetry: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The retry stays reachable rather than being clipped off the bottom.
      expect(find.text('Retry'), findsOneWidget);
    });

    // The enrollment handoff screen shows an error under its steps, inside a
    // Column. A state that always opened a viewport of its own would be handed
    // an unbounded height there and throw.
    testWidgets('embeds inside a column without opening its own viewport',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Text('Step 1'),
                const Spacer(),
                AppErrorView(
                  title: 'Handoff failed',
                  message: 'Try again.',
                  onRetry: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Handoff failed'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppPageState),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
    });
  });
}
