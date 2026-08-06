import 'dart:math' as math;

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _luminance(Color c) {
  double channel(double v) {
    final double sv = v / 255.0;
    return sv <= 0.03928 ? sv / 12.92 : math.pow((sv + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = channel((c.r * 255).roundToDouble());
  final g = channel((c.g * 255).roundToDouble());
  final b = channel((c.b * 255).roundToDouble());
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  // `AppTheme` builds its text theme through `google_fonts`, which reaches for
  // the asset bundle. The groups below use plain `test()` rather than
  // `testWidgets()`, so nothing initialises the binding for them and every
  // theme assertion died before it could run.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Contrast — light theme', () {
    test('primary text on surface', () {
      expect(
        contrastRatio(
          AppColors.textPrimaryLight,
          AppColors.surfaceLight,
        ),
        greaterThan(4.5),
      );
    });

    test('secondary text on surface', () {
      expect(
        contrastRatio(
          AppColors.textSecondaryLight,
          AppColors.surfaceLight,
        ),
        greaterThan(4.5),
      );
    });

    test('brand text on brand primary', () {
      expect(
        contrastRatio(
          AppColors.brandOnPrimary,
          AppColors.brandPrimary,
        ),
        greaterThan(4.5),
      );
    });
  });

  group('Contrast — dark theme', () {
    test('primary text on surface', () {
      expect(
        contrastRatio(
          AppColors.textPrimaryDark,
          AppColors.surfaceDark,
        ),
        greaterThan(4.5),
      );
    });

    test('secondary text on surface', () {
      expect(
        contrastRatio(
          AppColors.textSecondaryDark,
          AppColors.surfaceDark,
        ),
        greaterThan(4.5),
      );
    });
  });

  group('Theme sanity', () {
    test('light + dark build without error', () {
      expect(AppTheme.light(), isNotNull);
      expect(AppTheme.dark(), isNotNull);
    });

    // The brand pair inverts between themes rather than holding one constant.
    // The seal is a deep archival green: correct as ink on paper, unreadable
    // as ink on the dark ground, where the lifted tone takes over and the
    // ground itself becomes `onPrimary`. Asserting one flat colour across both
    // themes is what let a barely-3:1 selected-tab label look acceptable.
    //
    // These assert on tokens rather than on a built `ThemeData`: `AppTheme`
    // pulls Inter through `google_fonts`, which wants the network, and a
    // contrast rule should not go red because a test machine is offline.
    test('brand ink follows the ground it sits on', () {
      expect(AppColors.brand(isDark: false), AppColors.brandPrimary);
      expect(AppColors.brand(isDark: true), AppColors.brandOnDark);
    });

    test('the brand pair is legible on both grounds', () {
      for (final (name, isDark, ground) in [
        ('light', false, AppColors.surfaceLight),
        ('dark', true, AppColors.surfaceDark),
      ]) {
        expect(
          contrastRatio(AppColors.brand(isDark: isDark), ground),
          greaterThanOrEqualTo(4.5),
          reason: 'brand ink must read as text on the $name scaffold',
        );
      }
      // Filled brand buttons: the seal carries `brandOnPrimary` in light, and
      // in dark the lifted tone carries the ground itself.
      expect(
        contrastRatio(AppColors.brandPrimary, AppColors.brandOnPrimary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(AppColors.brandOnDark, AppColors.surfaceDark),
        greaterThanOrEqualTo(4.5),
      );
    });

    // WCAG 1.4.11: a field's outline is the only thing identifying it, so it
    // gets its own token rather than borrowing the decorative hairline. Both
    // the scaffold and the alt surface a field is filled with have to clear.
    test('control boundaries clear 3:1 on both scaffolds', () {
      for (final (name, isDark, ground, groundAlt) in [
        ('light', false, AppColors.surfaceLight, AppColors.surfaceLightAlt),
        ('dark', true, AppColors.surfaceDark, AppColors.surfaceDarkAlt),
      ]) {
        final border = AppColors.borderControl(isDark: isDark);
        expect(
          contrastRatio(border, ground),
          greaterThanOrEqualTo(3.0),
          reason: 'control outline must be identifiable on the $name page',
        );
        expect(
          contrastRatio(border, groundAlt),
          greaterThanOrEqualTo(3.0),
          reason: 'control outline must survive the $name field fill',
        );
      }
    });

    // The hairline has the opposite job: it separates rows without asking for
    // attention, so it is deliberately far below the control threshold. If
    // these ever converge, one of the two tokens has lost its purpose.
    test('hairlines stay quieter than control boundaries', () {
      for (final (isDark, ground) in [
        (false, AppColors.surfaceLight),
        (true, AppColors.surfaceDark),
      ]) {
        final hairline = isDark ? AppColors.borderDark : AppColors.borderLight;
        expect(
          contrastRatio(hairline, ground),
          lessThan(contrastRatio(AppColors.borderControl(isDark: isDark), ground)),
        );
        expect(
          contrastRatio(hairline, ground),
          greaterThan(1.25),
          reason: 'a hairline still has to be visible',
        );
      }
    });
  });
}
