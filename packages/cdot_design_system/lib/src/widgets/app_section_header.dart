import 'package:flutter/material.dart';

import '../accessibility/semantic_helpers.dart';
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          SemanticHelpers.heading(
            Text(
              label.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const Spacer(),
          if (actionLabel != null)
            TextButton(
              onPressed: onActionTap,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
                tapTargetSize: MaterialTapTargetSize.padded,
                textStyle: theme.textTheme.labelLarge,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}
