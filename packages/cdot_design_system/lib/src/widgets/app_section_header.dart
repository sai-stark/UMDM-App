import 'package:flutter/material.dart';

import '../accessibility/semantic_helpers.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    required this.label,
    super.key,
    this.actionLabel,
    this.onActionTap,
  });

  final String label;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
      child: Row(
        children: [
          // Accent bar — same visual grammar as Linear's sidebar sections
          Container(
            width: 3,
            height: 14,
            margin: const EdgeInsets.only(right: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.brandPrimary.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SemanticHelpers.heading(
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
              ),
            ),
          ),
          const Spacer(),
          if (actionLabel != null)
            TextButton(
              onPressed: onActionTap,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
                tapTargetSize: MaterialTapTargetSize.padded,
                textStyle: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.brandPrimary,
                  fontWeight: FontWeight.w600,
                ),
                foregroundColor: AppColors.brandPrimary,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}
