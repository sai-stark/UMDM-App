import 'package:flutter/material.dart';

/// Brand and semantic color tokens for CDOT UMDM.
///
/// **Ink & paper.** The palette is built from warm archival neutrals rather
/// than the blue-tinted grays every framework ships by default, and spends its
/// single accent — a deep archival green — only on brand and affirmative state.
/// The intent is a printed departmental record: quiet, authoritative, ages
/// well. Colour is a signal here, never decoration.
///
/// Every pair below is measured, not eyeballed. Body/secondary/tertiary text
/// clears 4.5:1 on all three surfaces in both themes; control boundaries clear
/// 3:1 per WCAG 1.4.11. Ratios quoted in comments are against the scaffold
/// surface of the matching theme unless stated otherwise.
abstract final class AppColors {
  // ---------------------------------------------------------------------
  // Brand — the seal
  // ---------------------------------------------------------------------

  /// Light-theme brand. 9.56:1 as text on paper, and safe as a fill because
  /// [brandOnPrimary] rides it at the same ratio.
  static const brandPrimary = Color(0xFF1F4A3D);

  /// Pressed and container states. 13.10:1 on paper.
  static const brandPrimaryDark = Color(0xFF143329);

  /// Mid-seal. Deliberately the one token tuned to survive *both* grounds so a
  /// single focus ring can serve both themes: 3.67:1 on paper, 4.92:1 on the
  /// dark ground, and still ≥3:1 on the alt surfaces of each.
  static const brandAccent = Color(0xFF4E8F6E);

  /// Dark-theme brand ink. The seal itself is too dark to read on the dark
  /// ground, so brand *text and icons* switch to this above 9:1. Prefer
  /// [brand] over reaching for either constant directly.
  static const brandOnDark = Color(0xFF7FC4A3);

  static const brandOnPrimary = Color(0xFFFBFAF7);

  /// Brand ink for the given brightness. Use this for text, icons and
  /// selected-state tinting; use [brandPrimary] for fills that carry
  /// [brandOnPrimary] on top.
  static Color brand({required bool isDark}) =>
      isDark ? brandOnDark : brandPrimary;

  // ---------------------------------------------------------------------
  // Semantic — print-derived, never fluorescent
  // ---------------------------------------------------------------------

  static const success = Color(0xFF2E6B4F);
  static const warning = Color(0xFF7F5310);
  static const danger = Color(0xFFA33327);
  static const info = Color(0xFF2C5578);

  /// Dark-theme semantic ink. The light-theme values invert to mud on the dark
  /// ground, so each tone has a lifted twin (all ≥7.8:1 on the ground).
  static const successDark = Color(0xFF7ABF98);
  static const warningDark = Color(0xFFD9A44E);
  static const dangerDark = Color(0xFFE8907F);
  static const infoDark = Color(0xFF8FB6D9);

  /// Chip and banner fills. Pitched at ~1.30:1 against their scaffold — enough
  /// that the chip reads as a distinct object, quiet enough that a screen full
  /// of them still looks calm. Their matching ink clears 4.5:1 *on the fill*,
  /// which is the pair that actually ships; amber is the tight one at 4.63:1.
  static const successSurface = Color(0xFFD0E1D4);
  static const warningSurface = Color(0xFFECDBB8);
  static const dangerSurface = Color(0xFFF1D8D1);
  static const infoSurface = Color(0xFFD4DEEB);

  static const successSurfaceDark = Color(0xFF182E22);
  static const warningSurfaceDark = Color(0xFF322714);
  static const dangerSurfaceDark = Color(0xFF3F211D);
  static const infoSurfaceDark = Color(0xFF1B2B39);

  /// Semantic ink for the given brightness.
  static Color successInk({required bool isDark}) =>
      isDark ? successDark : success;
  static Color warningInk({required bool isDark}) =>
      isDark ? warningDark : warning;
  static Color dangerInk({required bool isDark}) =>
      isDark ? dangerDark : danger;
  static Color infoInk({required bool isDark}) => isDark ? infoDark : info;

  // ---------------------------------------------------------------------
  // Surface — paper (light)
  // ---------------------------------------------------------------------

  static const surfaceLight = Color(0xFFFBFAF7);
  static const surfaceLightAlt = Color(0xFFF4F1EA);
  static const surfaceLightMuted = Color(0xFFEAE6DC);

  // Surface — ink ground (dark)
  static const surfaceDark = Color(0xFF12110F);
  static const surfaceDarkAlt = Color(0xFF1A1815);
  static const surfaceDarkMuted = Color(0xFF23201C);

  // ---------------------------------------------------------------------
  // Text
  // ---------------------------------------------------------------------

  // Light: 17.92 / 9.11 / 5.55 on paper; the tertiary tone still holds
  // 4.65:1 on the muted surface, which is its worst case.
  static const textPrimaryLight = Color(0xFF14120E);
  static const textSecondaryLight = Color(0xFF4A453C);
  static const textTertiaryLight = Color(0xFF6B6558);
  static const textDisabledLight = Color(0xFF948D7E);

  // Dark: 17.32 / 10.99 / 6.19 on the ground; tertiary holds 5.32:1 on muted.
  static const textPrimaryDark = Color(0xFFF7F5F0);
  static const textSecondaryDark = Color(0xFFCBC5B9);
  static const textTertiaryDark = Color(0xFF9A9386);
  static const textDisabledDark = Color(0xFF5C564C);

  // ---------------------------------------------------------------------
  // Structure
  // ---------------------------------------------------------------------
  //
  // Two jobs, deliberately split — the old palette conflated them and let a
  // 1.24:1 hairline stand in for an input outline.
  //
  //  * hairlines ([borderLight] / [borderDark]) separate rows in a spec list
  //    or rule off a section. They carry no state, identify no control, and
  //    are *supposed* to whisper: 1.36:1 light, 1.44:1 dark.
  //  * control boundaries ([borderControlLight] / [borderControlDark]) are the
  //    only thing distinguishing a text field or a focusable card from the
  //    page, so WCAG 1.4.11 applies and they clear 3:1 against both the
  //    scaffold and the alt surface a field is filled with.

  static const borderLight = Color(0xFFDDD8CE);
  static const borderLightStrong = Color(0xFFC3BCAC);
  static const borderControlLight = Color(0xFF8F8368);

  static const borderDark = Color(0xFF35302A);
  static const borderDarkStrong = Color(0xFF4C453B);
  static const borderControlDark = Color(0xFF746858);

  /// Boundary for anything the user can focus, type into, or actuate.
  static Color borderControl({required bool isDark}) =>
      isDark ? borderControlDark : borderControlLight;

  // ---------------------------------------------------------------------
  // Skeleton placeholders
  // ---------------------------------------------------------------------
  //
  // Retuned to paper, but the reasoning is unchanged from the previous
  // palette: drawn in a border tone a placeholder bar sits near 1.4:1 against
  // the scaffold, which on a phone in daylight is an empty page. These land at
  // 1.90:1 light and 2.13:1 dark — unmistakably present, still clearly not
  // content — clearing the floors `widgets_test.dart` sets after the earlier
  // "no loading animation" report.
  static const skeletonLight = Color(0xFFC2B7A2);
  static const skeletonDark = Color(0xFF51493F);

  // The travelling highlight in the loading sweep. Its distance from the base
  // is what makes the motion readable, so it stays a token in its own right
  // rather than a lerp toward the surface: 1.74:1 light, 1.78:1 dark.
  static const skeletonHighlightLight = Color(0xFFF3F0E9);
  static const skeletonHighlightDark = Color(0xFF786F5D);

  /// Placeholder fill for the given brightness.
  static Color skeletonBase({required bool isDark}) =>
      isDark ? skeletonDark : skeletonLight;

  /// Sweep highlight for the given brightness.
  static Color skeletonHighlight({required bool isDark}) =>
      isDark ? skeletonHighlightDark : skeletonHighlightLight;

  // ---------------------------------------------------------------------
  // Focus & overlay
  // ---------------------------------------------------------------------

  /// See [brandAccent] — chosen so one ring serves both themes.
  static const focusRing = brandAccent;

  static const scrim = Color(0xA6100E0B);
}
