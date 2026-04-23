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

    test('primary colour in both themes is brand primary', () {
      expect(AppTheme.light().colorScheme.primary, AppColors.brandPrimary);
      expect(AppTheme.dark().colorScheme.primary, AppColors.brandPrimary);
    });
  });
}
