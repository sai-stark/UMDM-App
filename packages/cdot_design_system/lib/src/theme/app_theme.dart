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
    // Hairline: separates rows, rules off sections, carries no state.
    final Color border =
        isDark ? AppColors.borderDark : AppColors.borderLight;
    // Control boundary: 3:1, the only thing identifying a field or a
    // focusable surface. See the note in AppColors on why these differ.
    final Color borderControl = AppColors.borderControl(isDark: isDark);
    // Brand ink for this brightness — the seal is unreadable on the dark
    // ground, so text and icons switch to the lifted tone.
    final Color brand = AppColors.brand(isDark: isDark);

    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      // M3 inverts the brand pair in dark: `primary` becomes the light tone so
      // it reads as ink, and `onPrimary` becomes the ground so filled buttons
      // still work. Both directions measure above 9:1.
      primary: brand,
      onPrimary: isDark ? AppColors.surfaceDark : AppColors.brandOnPrimary,
      primaryContainer:
          isDark ? AppColors.brandPrimary : AppColors.brandPrimaryDark,
      onPrimaryContainer: AppColors.brandOnPrimary,
      secondary: AppColors.brandAccent,
      onSecondary: AppColors.brandOnPrimary,
      secondaryContainer:
          isDark ? AppColors.surfaceDarkMuted : AppColors.surfaceLightMuted,
      onSecondaryContainer: textPrimary,
      error: AppColors.dangerInk(isDark: isDark),
      onError: isDark ? AppColors.surfaceDark : AppColors.brandOnPrimary,
      errorContainer:
          isDark ? AppColors.dangerSurfaceDark : AppColors.dangerSurface,
      onErrorContainer: AppColors.dangerInk(isDark: isDark),
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerHighest: surfaceAlt,
      onSurfaceVariant: textSecondary,
      // Material reads `outline` for control borders and `outlineVariant` for
      // dividers. The previous scheme had these the wrong way round, which is
      // how a 1.2:1 hairline ended up outlining text fields.
      outline: borderControl,
      outlineVariant: border,
      shadow: Colors.black,
      scrim: AppColors.scrim,
      inverseSurface:
          isDark ? AppColors.surfaceLight : AppColors.surfaceDark,
      onInverseSurface:
          isDark ? AppColors.textPrimaryLight : AppColors.textPrimaryDark,
      inversePrimary: AppColors.brandAccent,
      tertiary: AppColors.infoInk(isDark: isDark),
      onTertiary: isDark ? AppColors.surfaceDark : AppColors.brandOnPrimary,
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
        // titleLarge is already 16/w600 in the rebuilt scale; the old w700 and
        // -0.3 tracking were compensating for a scale that had no headroom.
        titleTextStyle: textTheme.titleLarge,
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
        // A field's outline is the only thing separating it from the page, so
        // it uses the 3:1 control token rather than the hairline.
        border: OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: borderControl),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: borderControl),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(color: AppColors.focusRing, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(
            color: AppColors.dangerInk(isDark: isDark),
            width: 1.5,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadii.mediumAll,
          borderSide: BorderSide(
            color: AppColors.dangerInk(isDark: isDark),
            width: 2,
          ),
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
        selectedItemColor: brand,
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
        indicatorColor: brand.withValues(alpha: 0.12),
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: AppRadii.cardAll,
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return textTheme.labelMedium?.copyWith(
              color: brand,
              fontWeight: FontWeight.w700,
            );
          }
          return textTheme.labelMedium?.copyWith(
            color: textSecondary,
            fontWeight: FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: brand, size: 22);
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
      focusColor: AppColors.focusRing.withValues(alpha: 0.20),
      hoverColor: brand.withValues(alpha: 0.06),
      splashColor: brand.withValues(alpha: 0.12),
      highlightColor: brand.withValues(alpha: 0.08),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
