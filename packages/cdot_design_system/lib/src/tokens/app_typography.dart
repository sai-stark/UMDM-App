import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography tokens.
///
/// **The scale runs 44 → 12sp across five clearly separated bands.** The
/// previous scale declared eleven styles that resolved to about six
/// distinguishable ones — six of them crammed into a 15→12sp band, with
/// `titleMedium` and `bodyLarge` differing only by weight — and topped out at
/// 32sp, a 2.7× range. Mastheads never read as mastheads because there was
/// nothing for them to tower over. This one spans 3.7× and gives every band
/// its own job.
///
/// **Weight runs the editorial direction, not the SaaS one.** Display sizes get
/// *lighter* (w300 at the top) and small text gets *heavier* (w700 at the
/// eyebrow), which is how set text behaves on paper. The old scale did the
/// reverse — w700 display over w400 body — which is what makes a screen read as
/// a dashboard rather than a record.
///
/// Devanagari falls through to the platform font, which may not carry every
/// weight; the light display weights degrade to the nearest available face
/// rather than breaking, and hierarchy still holds because the size steps carry
/// it on their own.
abstract final class AppTypography {
  static const String _familyName = 'Inter';

  /// Figures that hold their column when a value updates in place. Every
  /// number in a spec list, metric strip or table gets these.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// Applies [tabularFigures] to [style]. Use for any number that sits in a
  /// column or ticks in place — never for prose.
  static TextStyle tabular(TextStyle style) =>
      style.copyWith(fontFeatures: tabularFigures);

  static TextTheme build({required bool isDark}) {
    final Color primary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final Color secondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    // `google_fonts` pulls Inter with Latin + Cyrillic. Hindi (Devanagari)
    // falls back to the platform default, which ships the correct script.
    final base = GoogleFonts.interTextTheme();

    TextStyle? style(
      TextStyle? from, {
      required double size,
      required FontWeight weight,
      required double height,
      double letterSpacing = 0,
      Color? color,
    }) =>
        from?.copyWith(
          fontFamily: _familyName,
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: letterSpacing,
          color: color ?? primary,
        );

    return TextTheme(
      // Display — Dossier mastheads only. Light, tightly tracked, set to tower
      // over everything else on the screen.
      displayLarge: style(
        base.displayLarge,
        size: 44,
        weight: FontWeight.w300,
        height: 1.06,
        letterSpacing: -1.4,
      ),
      displayMedium: style(
        base.displayMedium,
        size: 34,
        weight: FontWeight.w400,
        height: 1.14,
        letterSpacing: -0.8,
      ),
      displaySmall: style(
        base.displaySmall,
        size: 27,
        weight: FontWeight.w500,
        height: 1.20,
        letterSpacing: -0.4,
      ),

      // Headline — screen titles and numbered section rules.
      headlineLarge: style(
        base.headlineLarge,
        size: 22,
        weight: FontWeight.w600,
        height: 1.27,
        letterSpacing: -0.2,
      ),
      headlineMedium: style(
        base.headlineMedium,
        size: 19,
        weight: FontWeight.w600,
        height: 1.32,
        letterSpacing: -0.1,
      ),
      headlineSmall: style(
        base.headlineSmall,
        size: 17,
        weight: FontWeight.w600,
        height: 1.36,
      ),

      // Title — card and row headings.
      titleLarge: style(
        base.titleLarge,
        size: 16,
        weight: FontWeight.w600,
        height: 1.40,
      ),
      titleMedium: style(
        base.titleMedium,
        size: 15,
        weight: FontWeight.w500,
        height: 1.45,
      ),
      titleSmall: style(
        base.titleSmall,
        size: 13,
        weight: FontWeight.w600,
        height: 1.40,
        letterSpacing: 0.1,
      ),

      // Body — 14sp floor, generous leading for dense record screens.
      bodyLarge: style(
        base.bodyLarge,
        size: 16,
        weight: FontWeight.w400,
        height: 1.55,
      ),
      bodyMedium: style(
        base.bodyMedium,
        size: 14,
        weight: FontWeight.w400,
        height: 1.55,
      ),
      bodySmall: style(
        base.bodySmall,
        size: 13,
        weight: FontWeight.w400,
        height: 1.50,
        color: secondary,
      ),

      // Label — controls, then the uppercase eyebrow. `labelMedium` and
      // `labelSmall` share a size on purpose: they are separated by weight and
      // a 6× difference in tracking, not by 1sp nobody can see. Nothing drops
      // below 12sp; this is a government deployment.
      labelLarge: style(
        base.labelLarge,
        size: 13,
        weight: FontWeight.w600,
        height: 1.30,
        letterSpacing: 0.2,
      ),
      labelMedium: style(
        base.labelMedium,
        size: 12,
        weight: FontWeight.w500,
        height: 1.30,
        letterSpacing: 0.2,
        color: secondary,
      ),
      labelSmall: style(
        base.labelSmall,
        size: 12,
        weight: FontWeight.w700,
        height: 1.30,
        letterSpacing: 1.2,
        color: secondary,
      ),
    );
  }
}
