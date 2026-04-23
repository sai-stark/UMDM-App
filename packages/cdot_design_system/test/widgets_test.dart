import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {bool dark = false}) {
  return MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Scaffold(body: child),
  );
}

void main() {
  group('AppButton', () {
    testWidgets('renders label and handles tap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          AppButton(label: 'Tap me', onPressed: () => taps++),
        ),
      );
      expect(find.text('Tap me'), findsOneWidget);
      await tester.tap(find.text('Tap me'));
      expect(taps, 1);
    });

    testWidgets('disabled when onPressed is null', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppButton(label: 'Nope', onPressed: null)),
      );
      final s = tester.getSemantics(find.text('Nope'));
      expect(s.hasFlag(SemanticsFlag.isEnabled), isFalse);
    });

    testWidgets('loading shows spinner and suppresses taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          AppButton(
            label: 'Save',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppButton));
      expect(taps, 0);
    });
  });

  group('AppCard', () {
    testWidgets('outlined renders without shadow', (tester) async {
      await tester.pumpWidget(_wrap(const AppCard(child: Text('Hello'))));
      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('tap callback fires when provided', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(AppCard(onTap: () => taps++, child: const Text('Tap'))),
      );
      await tester.tap(find.text('Tap'));
      expect(taps, 1);
    });
  });

  group('AppTextField', () {
    testWidgets('renders label and error text with live region', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AppTextField(
            label: 'Token',
            errorText: 'Invalid',
            required: true,
          ),
        ),
      );
      expect(find.text('Token'), findsOneWidget);
      expect(find.text('Invalid'), findsOneWidget);
    });

    testWidgets('password reveal toggles obscurity', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppTextField(label: 'Password', obscureText: true)),
      );
      final Finder toggle = find.byTooltip('Show password');
      expect(toggle, findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Hide password'), findsOneWidget);
    });
  });

  group('AppStatusChip', () {
    testWidgets('renders label and icon', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AppStatusChip(
            label: 'Compliant',
            tone: AppStatusTone.success,
            icon: Icons.check_circle,
          ),
        ),
      );
      expect(find.text('Compliant'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });
  });

  group('AppBadge', () {
    testWidgets('dot variant', (tester) async {
      await tester.pumpWidget(_wrap(const AppBadge()));
      expect(find.bySemanticsLabel('Notification indicator'), findsOneWidget);
    });

    testWidgets('count variant caps at max', (tester) async {
      await tester.pumpWidget(_wrap(const AppBadge(count: 250, maxDisplay: 99)));
      expect(find.text('99+'), findsOneWidget);
    });
  });

  group('AppAvatar', () {
    testWidgets('renders initials', (tester) async {
      await tester.pumpWidget(_wrap(const AppAvatar(initials: 'AK')));
      expect(find.text('AK'), findsOneWidget);
    });
  });

  group('AppListTile', () {
    testWidgets('renders title + subtitle + trailing', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AppListTile(
            title: 'Wi-Fi',
            subtitle: 'CDOT-Secure',
            trailing: Icon(Icons.chevron_right),
          ),
        ),
      );
      expect(find.text('Wi-Fi'), findsOneWidget);
      expect(find.text('CDOT-Secure'), findsOneWidget);
    });
  });

  group('AppSectionHeader', () {
    testWidgets('uppercase + optional action', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          AppSectionHeader(
            label: 'Account',
            actionLabel: 'Edit',
            onActionTap: () => tapped = true,
          ),
        ),
      );
      expect(find.text('ACCOUNT'), findsOneWidget);
      await tester.tap(find.text('Edit'));
      expect(tapped, isTrue);
    });
  });

  group('AppEmptyState / AppErrorView / AppLoadingView', () {
    testWidgets('empty state renders title + action', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          AppEmptyState(
            title: 'Nothing here',
            message: 'Check back later.',
            actionLabel: 'Refresh',
            onAction: () => taps++,
          ),
        ),
      );
      expect(find.text('Nothing here'), findsOneWidget);
      await tester.tap(find.text('Refresh'));
      expect(taps, 1);
    });

    testWidgets('error view shows retry', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          AppErrorView(
            title: 'Failed',
            message: 'Try again.',
            onRetry: () => taps++,
          ),
        ),
      );
      await tester.tap(find.text('Retry'));
      expect(taps, 1);
    });

    testWidgets('loading view announces', (tester) async {
      await tester.pumpWidget(_wrap(const AppLoadingView(lineCount: 3)));
      expect(find.bySemanticsLabel('Loading content'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
    });
  });
}
