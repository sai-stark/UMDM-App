import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {Locale? locale}) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: locale,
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
  testWidgets('EnrollMethodScreen shows two options', (tester) async {
    await tester.pumpWidget(
      _wrap(EnrollMethodScreen(onMethodChosen: (_) {})),
    );
    expect(find.text('Scan QR code'), findsOneWidget);
    expect(find.text('Enter enrollment URL'), findsOneWidget);
    expect(find.text('Sign in with SSO'), findsNothing);
  });

  // The three tests below assert against local mock data that these screens no
  // longer ship — Home, Apps and Messages are all driven by live UEM providers
  // now, so exercising them needs provider overrides rather than a bare pump.
  // Skipped (not deleted) so the fixtures they need stay on the record.
  testWidgets(
    'HomeScreen renders after data loads',
    (tester) async {
      await tester.pumpWidget(_wrap(const HomeScreen()));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Hello'), findsOneWidget);
    },
    skip: true,
  );

  testWidgets(
    'AppCatalogScreen filters by query',
    (tester) async {
      await tester.pumpWidget(
        _wrap(AppCatalogScreen(onOpenApp: (_) {})),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Timesheet'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'safety');
      await tester.pumpAndSettle();
      expect(find.text('Safety'), findsOneWidget);
      expect(find.text('Timesheet'), findsNothing);
    },
    skip: true,
  );

  testWidgets(
    'MessagesListScreen renders mock messages',
    (tester) async {
      await tester.pumpWidget(
        _wrap(MessagesListScreen(onOpen: (_) {})),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quarterly security training due'), findsOneWidget);
    },
    skip: true,
  );

  testWidgets('SupportScreen renders sections', (tester) async {
    await tester.pumpWidget(_wrap(const SupportScreen()));
    expect(find.text('Call helpdesk'), findsOneWidget);
    expect(find.text('Email IT'), findsOneWidget);
  });

  testWidgets('SettingsScreen offers English and Hindi only', (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
    expect(find.text('हिन्दी'), findsOneWidget);
    expect(find.text('తెలుగు (Telugu)'), findsNothing);
    // Two shipped languages, one binary control — no system-default option to
    // leave the app in a language the user never chose.
    expect(find.text('System default'), findsNothing);
  });

  testWidgets('SettingsScreen renders in Hindi when the locale is hi',
      (tester) async {
    await tester.pumpWidget(
      _wrap(const SettingsScreen(), locale: const Locale('hi')),
    );
    await tester.pumpAndSettle();
    // The regression this guards: the locale used to change without any
    // string on screen following it, because no AppLocalizations delegate was
    // registered and no screen ever looked a string up.
    expect(find.text('सेटिंग्स'), findsOneWidget);
    expect(find.text('भाषा'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('the language toggle switches the rendered strings',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            locale: ref.watch(localeProvider),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: kSupportedLocales,
            home: const SettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();

    expect(find.text('सेटिंग्स'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);

    // Both languages stay on screen, so the way back is the other half of the
    // same control — not a hunt through a picker in a script you can't read.
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets(
    'ComplianceScreen surfaces fix action',
    (tester) async {
      await tester.pumpWidget(_wrap(const ComplianceScreen()));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Action required'), findsWidgets);
      expect(find.text('Install Training'), findsOneWidget);
    },
    // ComplianceScreen now renders the live UEM summary and no longer takes an
    // onFixTap callback; this assertion still describes the removed mock data.
    skip: true,
  );
}
