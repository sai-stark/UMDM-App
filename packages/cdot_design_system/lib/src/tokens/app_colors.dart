import 'package:flutter/material.dart';

/// Brand and semantic color tokens for CDOT UMDM.
///
/// Refined with a sleek, clean editorial SaaS design system (reminiscent of Linear/Stripe).
/// Intentionally avoids fluorescent cyber-neons for a highly professional, secure visual feel.
abstract final class AppColors {
  // Brand
  static const brandPrimary = Color(0xFF4F46E5); // Premium Slate-Indigo
  static const brandPrimaryDark = Color(0xFF3730A3);
  static const brandAccent = Color(0xFF6366F1);
  static const brandOnPrimary = Color(0xFFFFFFFF);

  // Semantic
  static const success = Color(0xFF10B981); // Emerald Green
  static const successSurface = Color(0xFFECFDF5);
  static const warning = Color(0xFFF59E0B); // Amber
  static const warningSurface = Color(0xFFFEF3C7);
  static const danger = Color(0xFFEF4444); // Coral Red
  static const dangerSurface = Color(0xFFFEE2E2);
  static const info = Color(0xFF3B82F6); // Soft Blue
  static const infoSurface = Color(0xFFEFF6FF);

  // Dark-mode semantic surfaces (muted variants for chip legibility)
  static const successSurfaceDark = Color(0xFF064E3B);
  static const warningSurfaceDark = Color(0xFF78350F);
  static const dangerSurfaceDark = Color(0xFF7F1D1D);
  static const infoSurfaceDark = Color(0xFF1E3A8A);

  // Surface, light theme
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceLightAlt = Color(0xFFF9FAFB); // Cool Off-White
  static const surfaceLightMuted = Color(0xFFF3F4F6);

  // Surface, dark theme (sleek deep midnight)
  static const surfaceDark = Color(0xFF090A0F);
  static const surfaceDarkAlt = Color(0xFF10121A);
  static const surfaceDarkMuted = Color(0xFF181A24);

  // Text, light theme
  static const textPrimaryLight = Color(0xFF111827); // Very Dark Gray
  static const textSecondaryLight = Color(0xFF4B5563);
  static const textTertiaryLight = Color(0xFF6B7280);
  static const textDisabledLight = Color(0xFF9CA3AF);

  // Text, dark theme
  static const textPrimaryDark = Color(0xFFF9FAFB);
  static const textSecondaryDark = Color(0xFFD1D5DB);
  static const textTertiaryDark = Color(0xFF9CA3AF);
  static const textDisabledDark = Color(0xFF4B5563);

  // Borders & dividers (Ultra thin, subtle borders)
  static const borderLight = Color(0xFFE5E7EB);
  static const borderLightStrong = Color(0xFFD1D5DB);
  static const borderDark = Color(0xFF1F2937);
  static const borderDarkStrong = Color(0xFF374151);

  // Skeleton placeholders.
  //
  // Deliberately stronger than the border tokens. Drawn in `borderLightStrong`
  // a placeholder bar sits at 1.47:1 against the white scaffold, which on a
  // phone in daylight is an empty page. These land near 1.9:1 light and 2.1:1
  // dark: unmistakably present, still clearly not content.
  static const skeletonLight = Color(0xFFB9BFC8);
  static const skeletonDark = Color(0xFF3F4756);

  // The travelling highlight in the loading sweep. Its distance from the base
  // is what makes the motion readable, so it is a token in its own right
  // rather than a lerp toward the surface: 1.66:1 light, 2.03:1 dark.
  static const skeletonHighlightLight = Color(0xFFF1F3F6);
  static const skeletonHighlightDark = Color(0xFF6B7688);

  /// Placeholder fill for the given brightness.
  static Color skeletonBase({required bool isDark}) =>
      isDark ? skeletonDark : skeletonLight;

  /// Sweep highlight for the given brightness.
  static Color skeletonHighlight({required bool isDark}) =>
      isDark ? skeletonHighlightDark : skeletonHighlightLight;

  // Focus
  static const focusRing = brandAccent;

  // Overlay
  static const scrim = Color(0x99000000);
}
