import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

enum AppStatusTone { success, warning, danger, info, neutral }

/// The foreground/background pair a tone resolves to in the current theme.
@immutable
class AppToneColors {
  const AppToneColors({required this.foreground, required this.background});

  final Color foreground;
  final Color background;
}

/// Resolves [tone] against [theme]. Shared by every surface that speaks in
/// tones (chips, page states, banners) so a tone means one thing everywhere and
/// a new surface cannot invent its own amber.
/// The background half of each pair already switched by theme; the foreground
/// did not, so every tone rendered its light-theme ink on a dark chip. Both
/// halves now resolve together — a tone is a *pair*, and splitting it is how a
/// 1.5:1 label ships.
AppToneColors appToneColors(ThemeData theme, AppStatusTone tone) {
  final bool dark = theme.brightness == Brightness.dark;
  switch (tone) {
    case AppStatusTone.success:
      return AppToneColors(
        foreground: AppColors.successInk(isDark: dark),
        background:
            dark ? AppColors.successSurfaceDark : AppColors.successSurface,
      );
    case AppStatusTone.warning:
      return AppToneColors(
        foreground: AppColors.warningInk(isDark: dark),
        background:
            dark ? AppColors.warningSurfaceDark : AppColors.warningSurface,
      );
    case AppStatusTone.danger:
      return AppToneColors(
        foreground: AppColors.dangerInk(isDark: dark),
        background:
            dark ? AppColors.dangerSurfaceDark : AppColors.dangerSurface,
      );
    case AppStatusTone.info:
      return AppToneColors(
        foreground: AppColors.infoInk(isDark: dark),
        background: dark ? AppColors.infoSurfaceDark : AppColors.infoSurface,
      );
    case AppStatusTone.neutral:
      return AppToneColors(
        foreground: theme.colorScheme.onSurfaceVariant,
        background: theme.colorScheme.surfaceContainerHighest,
      );
  }
}

/// Status chip that always pairs a color with an icon — never color alone.
/// Safe for colour-blind users and screen readers (icon is exposed).
class AppStatusChip extends StatelessWidget {
  const AppStatusChip({
    required this.label,
    required this.tone,
    required this.icon,
    super.key,
    this.compact = false,
  });

  final String label;
  final AppStatusTone tone;
  final IconData icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppToneColors colors = appToneColors(theme, tone);

    return Semantics(
      label: label,
      container: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? AppSpacing.xs : AppSpacing.sm,
          vertical: compact ? 2 : AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: AppRadii.smallAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: compact ? 12 : 14,
              color: colors.foreground,
            ),
            SizedBox(width: compact ? 4 : AppSpacing.xxs),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
