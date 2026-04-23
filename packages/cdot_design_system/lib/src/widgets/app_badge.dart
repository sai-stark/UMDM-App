import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';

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

  Color _color() {
    switch (tone) {
      case AppBadgeTone.neutral:
        return AppColors.textSecondaryLight;
      case AppBadgeTone.brand:
        return AppColors.brandPrimary;
      case AppBadgeTone.success:
        return AppColors.success;
      case AppBadgeTone.warning:
        return AppColors.warning;
      case AppBadgeTone.danger:
        return AppColors.danger;
      case AppBadgeTone.info:
        return AppColors.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color bg = _color();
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
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.brandOnPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
