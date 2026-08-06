import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_typography.dart';

enum AppBadgeTone { neutral, brand, success, warning, danger, info }

/// A small badge. [count] null -> dot badge. [count] set -> numeric badge.
class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    this.count,
    this.tone = AppBadgeTone.brand,
    this.maxDisplay = 99,
  });

  final int? count;
  final AppBadgeTone tone;
  final int maxDisplay;

  /// The badge is a filled pill, so it takes the tone's *ink* as its fill and
  /// the page ground as its text. That pairing inverts cleanly: a dark fill
  /// under light text on paper, a lifted fill under dark text on the ink
  /// ground. Every combination measures above 6:1.
  Color _fill({required bool isDark}) {
    switch (tone) {
      case AppBadgeTone.neutral:
        return isDark
            ? AppColors.textSecondaryDark
            : AppColors.textSecondaryLight;
      case AppBadgeTone.brand:
        return AppColors.brand(isDark: isDark);
      case AppBadgeTone.success:
        return AppColors.successInk(isDark: isDark);
      case AppBadgeTone.warning:
        return AppColors.warningInk(isDark: isDark);
      case AppBadgeTone.danger:
        return AppColors.dangerInk(isDark: isDark);
      case AppBadgeTone.info:
        return AppColors.infoInk(isDark: isDark);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color bg = _fill(isDark: isDark);
    if (count == null) {
      return Semantics(
        label: 'Notification indicator',
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        ),
      );
    }
    final String label =
        count! > maxDisplay ? '$maxDisplay+' : count!.toString();
    return Semantics(
      label: '$count notifications',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadii.cardAll,
        ),
        alignment: Alignment.center,
        // Tabular so a count ticking 9 → 10 doesn't shift the pill's width.
        child: Text(
          label,
          style: AppTypography.tabular(
            theme.textTheme.labelSmall!.copyWith(
              color: theme.colorScheme.surface,
              letterSpacing: 0,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}
