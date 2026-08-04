import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<AppLocalizations> _l10n(String locale) =>
    AppLocalizations.delegate.load(Locale(locale));

/// Wraps [child] in just enough app to resolve `context.l10n`.
Widget _app(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: kSupportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  group('first sync', () {
    test('only the states that clear on their own are pending', () {
      expect(
        ErrorPresentation.isPendingSync(DeviceIdentityException.noDeviceId),
        isTrue,
      );
      expect(
        ErrorPresentation.isPendingSync(DeviceIdentityException.noSession),
        isTrue,
      );
      expect(
        ErrorPresentation.isPendingSync(DeviceIdentityException.notListedYet),
        isTrue,
      );

      // An unassigned profile waits on an administrator, not on a sync, so
      // retrying it forever would be a lie told every fifteen seconds.
      expect(
        ErrorPresentation.isPendingSync(DeviceIdentityException.noProfileId),
        isFalse,
      );
      expect(
        ErrorPresentation.isPendingSync(NetworkUnavailableException.offline),
        isFalse,
      );
      expect(
        ErrorPresentation.isPendingSync(
          const UembApiException('HTTP 500', statusCode: 500),
        ),
        isFalse,
      );
    });

    testWidgets('a device the console has not registered yet is not an error',
        (tester) async {
      final en = await _l10n('en');

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => ErrorPresentation.view(
              context.l10n,
              DeviceIdentityException.noDeviceId,
              fallbackTitle: context.l10n.deviceErrorTitle,
              onRetry: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(en.syncPendingTitle), findsOneWidget);
      expect(find.text(en.syncPendingMessage), findsOneWidget);
      // Not the "could not load" language, and not the raw exception copy.
      expect(find.text(en.deviceErrorTitle), findsNothing);
      expect(find.text(DeviceIdentityException.noDeviceId.title), findsNothing);

      // Calm, not alarming: an icon that means "working on it".
      final state = tester.widget<AppPageState>(find.byType(AppPageState));
      expect(state.tone, AppStatusTone.info);
      expect(state.icon, Icons.sync_rounded);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('it speaks Hindi too', (tester) async {
      final hi = await _l10n('hi');

      await tester.pumpWidget(
        _app(
          SyncPendingView(onRetry: () {}),
          locale: const Locale('hi'),
        ),
      );
      await tester.pump();

      expect(find.text(hi.syncPendingTitle), findsOneWidget);
      expect(find.text(hi.actionCheckNow), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('it retries on its own, then backs off and says so',
        (tester) async {
      final en = await _l10n('en');
      var attempts = 0;

      await tester.pumpWidget(_app(SyncPendingView(onRetry: () => attempts++)));
      await tester.pump();

      // Nothing is asked of the user, so nothing should depend on them.
      expect(attempts, 0);

      await tester.pump(SyncPendingView.eagerInterval);
      expect(attempts, 1);
      expect(find.text(en.syncPendingTitle), findsOneWidget);

      // The rest of the first minute, at the eager cadence.
      for (var i = 1; i < SyncPendingView.eagerAttempts; i++) {
        await tester.pump(SyncPendingView.eagerInterval);
      }
      expect(attempts, SyncPendingView.eagerAttempts);

      // Past the minute the copy stops promising it is nearly done and names
      // the escalation path.
      expect(find.text(en.syncPendingSlowTitle), findsOneWidget);
      expect(find.text(en.syncPendingSlowMessage), findsOneWidget);

      // And it keeps going, slower, rather than giving up.
      await tester.pump(SyncPendingView.eagerInterval);
      expect(attempts, SyncPendingView.eagerAttempts);
      await tester.pump(
        SyncPendingView.patientInterval - SyncPendingView.eagerInterval,
      );
      expect(attempts, SyncPendingView.eagerAttempts + 1);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the manual check does not count towards the back-off',
        (tester) async {
      var attempts = 0;
      await tester.pumpWidget(_app(SyncPendingView(onRetry: () => attempts++)));
      await tester.pump();

      final en = await _l10n('en');
      await tester.tap(find.text(en.actionCheckNow));
      await tester.pump();
      expect(attempts, 1);
      // Still the reassuring copy: the user pressing a button is not evidence
      // that anything is slow.
      expect(find.text(en.syncPendingTitle), findsOneWidget);

      // And the press reset the clock rather than landing on top of the next
      // automatic attempt.
      await tester.pump(SyncPendingView.eagerInterval);
      expect(attempts, 2);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // The tabs are an indexed stack: looking around during the first sync
    // leaves several screens mounted and all waiting on the same chain.
    testWidgets('two waiting screens poll once between them, not twice',
        (tester) async {
      final en = await _l10n('en');
      var attempts = 0;

      await tester.pumpWidget(
        _app(
          Column(
            children: [
              Expanded(child: SyncPendingView(onRetry: () => attempts++)),
              Expanded(child: SyncPendingView(onRetry: () => attempts++)),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.text(en.syncPendingTitle), findsNWidgets(2));

      await tester.pump(SyncPendingView.eagerInterval);
      expect(attempts, 1);

      // And they agree about how long the wait has been, so one tab cannot say
      // "about a minute" while the other says it is overdue.
      for (var i = 1; i < SyncPendingView.eagerAttempts; i++) {
        await tester.pump(SyncPendingView.eagerInterval);
      }
      expect(attempts, SyncPendingView.eagerAttempts);
      expect(find.text(en.syncPendingSlowTitle), findsNWidgets(2));

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a retry in flight does not replace the message with a skeleton',
        (tester) async {
      final en = await _l10n('en');

      // What an invalidated chain looks like to a leaf: loading, carrying the
      // error it had before. `when` would show its loading branch here.
      const reloading = AsyncLoading<int>();
      final value = reloading.copyWithPrevious(
        const AsyncError<int>(
          DeviceIdentityException.noDeviceId,
          StackTrace.empty,
        ),
        isRefresh: false,
      );
      expect(value.isLoading, isTrue);

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => AsyncBody<int>(
              value: value,
              fallbackTitle: context.l10n.deviceErrorTitle,
              onRetry: () {},
              builder: (v) => Text('$v'),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(en.syncPendingTitle), findsOneWidget);
      expect(find.byType(AppLoadingView), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a real failure still reads as a failure', (tester) async {
      final en = await _l10n('en');

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => AsyncBody<int>(
              value: const AsyncError<int>(
                NetworkUnavailableException.offline,
                StackTrace.empty,
              ),
              fallbackTitle: context.l10n.deviceErrorTitle,
              onRetry: () {},
              builder: (v) => Text('$v'),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(en.errorOfflineTitle), findsOneWidget);
      expect(find.text(en.actionRetry), findsOneWidget);
      expect(find.text(en.syncPendingTitle), findsNothing);
    });
  });
}
