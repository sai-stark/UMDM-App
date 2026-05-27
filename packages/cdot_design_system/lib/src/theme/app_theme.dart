import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// Builds the application [ThemeData] for light and dark modes.
///
/// Feature code MUST NOT instantiate widgets with custom colors or radii;
/// consume this theme via `Theme.of(context)` through the design-system
/// widgets instead.
abstract final class AppTheme {
  static ThemeData light() => _build(brightness: Brightness.light);

  static ThemeData dark() => _build(brightness: Brightness.dark);

  static ThemeData _build({required Brightness brightness}) {
    final bool isDark = brightness == Brightness.dark;

    final Color surface =
        isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final Color surfaceAlt =
        isDark ? AppColors.surfaceDarkAlt : AppColors.surfaceLightAlt;
    final Color textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final Color textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final Color border =
        isDark ? AppColors.borderDark : AppColors.borderLight;

    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.brandPrimary,
      onPrimary: AppColors.brandOnPrimary,
      primaryContainer: AppColors.brandPrimaryDark,
      onPrimaryContainer: AppColors.brandOnPrimary,
      secondary: AppColors.brandAccent,
      onSecondary: AppColors.brandOnPrimary,
      secondaryContainer:
          isDark ? AppColors.surfaceDarkMuted : AppColors.surfaceLightMuted,
      onSecondaryContainer: textPrimary,
      error: AppColors.danger,
      onError: AppColors.brandOnPrimary,
      errorContainer:
          isDark ? AppColors.dangerSurfaceDark : AppColors.dangerSurface,
      onErrorContainer: isDark ? AppColors.textPrimaryDark : AppColors.danger,
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerHighest: surfaceAlt,
      onSurfaceVariant: textSecondary,
      outline: border,
      outlineVariant: isDark
          ? AppColors.borderDarkStrong
          : AppColors.borderLightStrong,
      shadow: Colors.black,
      scrim: AppColors.scrim,
      inverseSurface:
          isDark ? AppColors.surfaceLight : AppColors.surfaceDark,
      onInverseSurface:
          isDark ? AppColors.textPrimaryLight : AppColors.textPrimaryDark,
      inversePrimary: AppColors.brandAccent,
      tertiary: AppColors.info,
      onTertiary: AppColors.brandOnPrimary,
    );

    final TextTheme textTheme = AppTypography.build(isDark: isDark);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(
        color: border,
        space: 1,
        thickness: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.cardAll,
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: AppColors.brandAccent, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: AppColors.danger, width: 1.5),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: AppColors.danger, width: 2),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: textSecondary),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: isDark
              ? AppColors.textTertiaryDark
              : AppColors.textTertiaryLight,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: AppColors.brandPrimary,
        unselectedItemColor: textSecondary,
        selectedLabelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelLarge,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: AppColors.brandPrimary.withValues(alpha: 0.10),
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return textTheme.labelSmall?.copyWith(
              color: AppColors.brandPrimary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            );
          }
          return textTheme.labelSmall?.copyWith(
            color: textSecondary,
            fontWeight: FontWeight.w400,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.brandPrimary, size: 22);
          }
          return IconThemeData(color: textSecondary, size: 22);
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.modalAll,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: AppRadii.modalR),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            isDark ? AppColors.surfaceLight : AppColors.surfaceDark,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark
              ? AppColors.textPrimaryLight
              : AppColors.textPrimaryDark,
        ),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.mediumAll),
      ),
      focusColor: AppColors.focusRing.withValues(alpha: 0.2),
      hoverColor: AppColors.brandAccent.withValues(alpha: 0.06),
      splashColor: AppColors.brandAccent.withValues(alpha: 0.12),
      highlightColor: AppColors.brandAccent.withValues(alpha: 0.08),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
