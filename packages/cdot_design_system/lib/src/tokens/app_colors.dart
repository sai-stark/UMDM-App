import 'package:flutter/material.dart';

/// Brand and semantic color tokens for CDOT UMDM.
///
/// All values are picked so text-on-surface pairs clear WCAG AA (4.5:1) and
/// interactive-element pairs clear 3:1. See `accessibility_test.dart` for the
/// enforced contrast assertions.
abstract final class AppColors {
  // Brand
  static const brandPrimary = Color(0xFF1F4E79);
  static const brandPrimaryDark = Color(0xFF163E61);
  static const brandAccent = Color(0xFF2E75B6);
  static const brandOnPrimary = Color(0xFFFFFFFF);

  // Semantic
  static const success = Color(0xFF2E7D32);
  static const successSurface = Color(0xFFE6F4EA);
  static const warning = Color(0xFFB26A00);
  static const warningSurface = Color(0xFFFFF4E5);
  static const danger = Color(0xFFA93226);
  static const dangerSurface = Color(0xFFFDECEA);
  static const info = Color(0xFF1565C0);
  static const infoSurface = Color(0xFFE3F0FB);

  // Dark-mode semantic surfaces (muted variants so chips stay legible)
  static const successSurfaceDark = Color(0xFF1E3A23);
  static const warningSurfaceDark = Color(0xFF3E2D10);
  static const dangerSurfaceDark = Color(0xFF3E1C17);
  static const infoSurfaceDark = Color(0xFF14293F);

  // Surface — light
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceLightAlt = Color(0xFFF5F7FA);
  static const surfaceLightMuted = Color(0xFFEEF1F5);

  // Surface — dark
  static const surfaceDark = Color(0xFF121417);
  static const surfaceDarkAlt = Color(0xFF1A1D22);
  static const surfaceDarkMuted = Color(0xFF23272D);

  // Text — light theme
  static const textPrimaryLight = Color(0xFF1A1D22);
  static const textSecondaryLight = Color(0xFF525860);
  static const textTertiaryLight = Color(0xFF7A8089);
  static const textDisabledLight = Color(0xFFA5ABB3);

  // Text — dark theme
  static const textPrimaryDark = Color(0xFFF5F7FA);
  static const textSecondaryDark = Color(0xFFB5BAC2);
  static const textTertiaryDark = Color(0xFF8A8F97);
  static const textDisabledDark = Color(0xFF60656C);

  // Borders & dividers
  static const borderLight = Color(0xFFD8DDE3);
  static const borderLightStrong = Color(0xFFB4BBC4);
  static const borderDark = Color(0xFF2E3338);
  static const borderDarkStrong = Color(0xFF484E56);

  // Focus
  static const focusRing = brandAccent;

  // Overlay
  static const scrim = Color(0x99000000);
}
