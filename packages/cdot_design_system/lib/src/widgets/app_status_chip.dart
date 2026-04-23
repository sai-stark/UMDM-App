import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

enum AppStatusTone { success, warning, danger, info, neutral }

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

  _ToneColors _colors(ThemeData theme) {
    final bool dark = theme.brightness == Brightness.dark;
    switch (tone) {
      case AppStatusTone.success:
        return _ToneColors(
          foreground: AppColors.success,
          background: dark
              ? AppColors.successSurfaceDark
              : AppColors.successSurface,
        );
      case AppStatusTone.warning:
        return _ToneColors(
          foreground: AppColors.warning,
          background: dark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurface,
        );
      case AppStatusTone.danger:
        return _ToneColors(
          foreground: AppColors.danger,
          background:
              dark ? AppColors.dangerSurfaceDark : AppColors.dangerSurface,
        );
      case AppStatusTone.info:
        return _ToneColors(
          foreground: AppColors.info,
          background: dark ? AppColors.infoSurfaceDark : AppColors.infoSurface,
        );
      case AppStatusTone.neutral:
        return _ToneColors(
          foreground: theme.colorScheme.onSurfaceVariant,
          background: theme.colorScheme.surfaceContainerHighest,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final _ToneColors colors = _colors(theme);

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

class _ToneColors {
  const _ToneColors({required this.foreground, required this.background});
  final Color foreground;
  final Color background;
}
