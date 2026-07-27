import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography tokens. The scale follows a 4pt rhythm and tops out at 32sp;
/// minimum body size is 14sp. Default weight for titles is 500 (medium) — we
/// reserve 700 (bold) for display-size text only.
abstract final class AppTypography {
  static const String _familyName = 'Inter';

  static TextTheme build({required bool isDark}) {
    final Color primary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final Color secondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    // `google_fonts` pulls Inter with Latin + Cyrillic. Hindi (Devanagari)
    // falls back to the platform default, which ships the correct script.
    final base = GoogleFonts.interTextTheme();

    return TextTheme(
      displayLarge: base.displayLarge?.copyWith(
        fontFamily: _familyName,
        fontSize: 32,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        color: primary,
      ),
      displayMedium: base.displayMedium?.copyWith(
        fontFamily: _familyName,
        fontSize: 28,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: primary,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontFamily: _familyName,
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: primary,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontFamily: _familyName,
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: primary,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontFamily: _familyName,
        fontSize: 17,
        height: 1.35,
        fontWeight: FontWeight.w500,
        color: primary,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontFamily: _familyName,
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: primary,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontFamily: _familyName,
        fontSize: 15,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: primary,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontFamily: _familyName,
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: primary,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontFamily: _familyName,
        fontSize: 13,
        height: 1.35,
        fontWeight: FontWeight.w500,
        color: primary,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontFamily: _familyName,
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w500,
        color: secondary,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontFamily: _familyName,
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: secondary,
      ),
    );
  }
}
