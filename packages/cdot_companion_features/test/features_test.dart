import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: child,
    ),
  );
}

void main() {
  testWidgets('WelcomeScreen renders actions', (tester) async {
    var started = false;
    var signedIn = false;
    await tester.pumpWidget(
      _wrap(
        WelcomeScreen(
          onGetStarted: () => started = true,
          onSignIn: () => signedIn = true,
        ),
      ),
    );
    await tester.tap(find.text('Get started'));
    expect(started, isTrue);
    await tester.tap(find.text('Already enrolled? Sign in'));
    expect(signedIn, isTrue);
  });

  testWidgets('EnrollMethodScreen shows three options', (tester) async {
    await tester.pumpWidget(
      _wrap(EnrollMethodScreen(onMethodChosen: (_) {})),
    );
    expect(find.text('Scan QR code'), findsOneWidget);
    expect(find.text('Enter enrollment token'), findsOneWidget);
    expect(find.text('Sign in with SSO'), findsOneWidget);
  });

  testWidgets('HomeScreen renders after data loads', (tester) async {
    await tester.pumpWidget(_wrap(const HomeScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Hello'), findsOneWidget);
  });

  testWidgets('AppCatalogScreen filters by query', (tester) async {
    await tester.pumpWidget(
      _wrap(AppCatalogScreen(onOpenApp: (_) {})),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Timesheet'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'safety');
    await tester.pumpAndSettle();
    expect(find.text('Safety'), findsOneWidget);
    expect(find.text('Timesheet'), findsNothing);
  });

  testWidgets('MessagesListScreen renders mock messages', (tester) async {
    await tester.pumpWidget(
      _wrap(MessagesListScreen(onOpen: (_) {})),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quarterly security training due'), findsOneWidget);
  });

  testWidgets('SupportScreen renders sections', (tester) async {
    await tester.pumpWidget(_wrap(const SupportScreen()));
    expect(find.text('Call helpdesk'), findsOneWidget);
    expect(find.text('Email IT'), findsOneWidget);
  });

  testWidgets('SettingsScreen renders all languages', (tester) async {
    await tester.pumpWidget(_wrap(const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
    expect(find.text('हिन्दी (Hindi)'), findsOneWidget);
    expect(find.text('తెలుగు (Telugu)'), findsOneWidget);
  });

  testWidgets('ComplianceScreen surfaces fix action', (tester) async {
    await tester.pumpWidget(
      _wrap(ComplianceScreen(onFixTap: (_) {})),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Action required'), findsWidgets);
    expect(find.text('Install Training'), findsOneWidget);
  });
}
