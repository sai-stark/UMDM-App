import 'dart:math' as math;

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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
      // `required: true` composes the label and its asterisk into one
      // TextSpan tree, so the finder has to descend into rich text — and match
      // on containment, since the tree's plain text is 'Token *'.
      expect(
        find.textContaining('Token', findRichText: true),
        findsOneWidget,
      );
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
            icon: AppIcons.success,
          ),
        ),
      );
      expect(find.text('Compliant'), findsOneWidget);
      expect(find.byIcon(AppIcons.success), findsOneWidget);
    });
  });

  group('AppBadge', () {
    testWidgets('dot variant', (tester) async {
      await tester.pumpWidget(_wrap(const AppBadge()));
      expect(find.bySemanticsLabel('Notification indicator'), findsOneWidget);
    });

    testWidgets('count variant caps at max', (tester) async {
      await tester
          .pumpWidget(_wrap(const AppBadge(count: 250, maxDisplay: 99)));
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
            trailing: Icon(AppIcons.chevronRight),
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

    testWidgets('loading view takes a localised announcement', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppLoadingView(semanticsLabel: 'लोड हो रहा है')),
      );
      expect(find.bySemanticsLabel('लोड हो रहा है'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
    });

    // Two earlier versions of this skeleton were invisible in light mode:
    // first `surfaceContainerHighest` (#F9FAFB on #FFFFFF, ~1.02:1), then
    // `outlineVariant` (1.47:1), both of which read on a real phone as a blank
    // page. Placeholders are not text, so AA does not apply, but they still
    // have to be seen. These floors stop the bars fading out again.
    for (final (name, dark, floor) in [
      ('light', false, 1.75),
      ('dark', true, 2.0),
    ]) {
      testWidgets('skeleton bars stay visible in $name theme', (tester) async {
        await tester.pumpWidget(
          _wrap(const AppLoadingView(lineCount: 2), dark: dark),
        );
        final theme = dark ? AppTheme.dark() : AppTheme.light();
        final ratio = _contrast(
          AppColors.skeletonBase(isDark: dark),
          theme.colorScheme.surface,
        );
        expect(
          ratio,
          greaterThan(floor),
          reason: 'placeholder bars must be discernible against the page',
        );
        await tester.pump(const Duration(milliseconds: 50));
      });

      // Contrast against the page is only half of it: if the travelling
      // highlight sits too close to the bar it paints over, the sweep runs at
      // 60fps and nobody can see it. That was the second half of the "no
      // loading animation" report.
      testWidgets('sweep highlight reads against the bars in $name theme',
          (tester) async {
        final ratio = _contrast(
          AppColors.skeletonHighlight(isDark: dark),
          AppColors.skeletonBase(isDark: dark),
        );
        expect(
          ratio,
          greaterThan(1.6),
          reason: 'the sweep has to be visible, not merely present',
        );
      });
    }

    testWidgets('sweep actually runs by default', (tester) async {
      await tester.pumpWidget(_wrap(const AppLoadingView(lineCount: 3)));
      await tester.pump(const Duration(milliseconds: 400));
      // The old implementation started its controller from a flag read in
      // initState and pulsed an alpha nobody could see. Frames still being
      // scheduled a beat later is the cheap proof that motion is live.
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('sweep is suppressed under reduce-motion', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: AppLoadingView(lineCount: 3)),
          ),
        ),
      );
      // A running sweep leaves a repeating controller behind, so the test would
      // fail pumpAndSettle with "pumpAndSettle timed out". Settling proves the
      // animation was never started.
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Loading content'), findsOneWidget);
    });

    // The reason a device with Developer Options animation scale set to off
    // showed a frozen grey page: motion was the only thing reporting status.
    testWidgets('reduce-motion still states that the screen is loading',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: AppLoadingView(semanticsLabel: 'Loading content'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Loading content'), findsOneWidget);
    });

    testWidgets('briefing skeleton clears the status bar like Home does',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(top: 48)),
            child: Scaffold(
              body: AppLoadingView(shape: LoadingShape.briefing),
            ),
          ),
        ),
      );
      final scroll = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: find.byType(AppLoadingView),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect((scroll.padding! as EdgeInsets).top, greaterThan(48));
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('briefing skeleton splits into two columns when expanded',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(const AppLoadingView(shape: LoadingShape.briefing)),
      );
      expect(
        find.descendant(
          of: find.byType(AppLoadingView),
          matching: find.byType(Row),
        ),
        findsWidgets,
      );
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('rail shape drops the page chrome for inline use',
        (tester) async {
      await tester.pumpWidget(
        _wrap(const AppLoadingView(shape: LoadingShape.rail)),
      );
      // No scroll view, no status track: the page around it already has both.
      expect(
        find.descendant(
          of: find.byType(AppLoadingView),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('loading view scrolls so pull-to-refresh still works',
        (tester) async {
      await tester.pumpWidget(_wrap(const AppLoadingView(lineCount: 3)));
      expect(
        find.descendant(
          of: find.byType(AppLoadingView),
          matching: find.byType(Scrollable),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 50));
    });
  });
}

/// WCAG relative-luminance contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double luminance(Color c) =>
      0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  final la = luminance(a);
  final lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
