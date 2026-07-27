import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:cdot_launcher/cdot_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {LauncherController? controller, Locale? locale}) {
  return ProviderScope(
    overrides: [
      if (controller != null)
        launcherControllerProvider.overrideWithValue(controller),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: locale,
      // Launcher screens read their strings from AppLocalizations, so the
      // delegate has to be registered here exactly as the real app roots do.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: kSupportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets('LauncherHomeScreen renders mock apps', (tester) async {
    await tester.pumpWidget(_wrap(const LauncherHomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Timesheet'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
  });

  testWidgets('LockedScreen shows unlock time', (tester) async {
    await tester.pumpWidget(
      _wrap(
        LockedScreen(
          unlocksAt: DateTime(2026, 1, 1, 9),
          organizationName: 'C-DOT',
          supportContact: 'helpdesk@cdot.in',
        ),
      ),
    );
    expect(find.text('C-DOT — device locked'), findsOneWidget);
    expect(find.textContaining('09:00'), findsOneWidget);
  });

  testWidgets('ExitPasscodeScreen rejects wrong passcode', (tester) async {
    var exited = false;
    await tester.pumpWidget(
      _wrap(
        ExitPasscodeScreen(
          onSuccess: () => exited = true,
          requiredLength: 4,
        ),
        controller: MockLauncherController(exitPasscode: '1111'),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('9'));
    }
    await tester.pumpAndSettle();
    expect(exited, isFalse);
    expect(find.text('Incorrect passcode'), findsOneWidget);
  });

  testWidgets('ExitPasscodeScreen accepts correct passcode', (tester) async {
    var exited = false;
    await tester.pumpWidget(
      _wrap(
        ExitPasscodeScreen(
          onSuccess: () => exited = true,
          requiredLength: 4,
        ),
        controller: MockLauncherController(exitPasscode: '1234'),
      ),
    );
    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('3'));
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    expect(exited, isTrue);
  });

  test('MockLauncherController locks out after 5 failures', () async {
    final c = MockLauncherController(exitPasscode: 'secret');
    for (var i = 0; i < 5; i++) {
      final ok = await c.submitExitPasscode('wrong');
      expect(ok, isFalse);
    }
    expect(c.state.isLockedOutFromPasscode, isTrue);
    expect(c.state.failedPasscodeAttempts, 5);
    await c.dispose();
  });

  test('DeviceMode enum has all kiosk variants', () {
    expect(DeviceMode.values, contains(DeviceMode.kioskSingle));
    expect(DeviceMode.values, contains(DeviceMode.kioskMulti));
    expect(DeviceMode.values, contains(DeviceMode.webKiosk));
    expect(DeviceMode.values, contains(DeviceMode.locked));
  });
}
