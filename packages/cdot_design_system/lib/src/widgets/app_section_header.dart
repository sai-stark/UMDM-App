import 'package:flutter/material.dart';

import '../accessibility/semantic_helpers.dart';
import '../tokens/app_radii.dart';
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
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          // A short rule rather than a coloured tab: the seal marks the start
          // of a section the way a printed record does, without spending
          // colour on something that carries no state.
          Container(
            width: 2,
            height: 12,
            margin: const EdgeInsets.only(right: AppSpacing.xs),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.55),
              borderRadius: AppRadii.smallAll,
            ),
          ),
          // Uppercased for the eye only. The Semantics label keeps the
          // original casing so screen readers say "Account" rather than
          // spelling it out, and Devanagari is unaffected either way.
          SemanticHelpers.heading(
            Semantics(
              label: label,
              child: ExcludeSemantics(
                child: Text(
                  label.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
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
                textStyle: theme.textTheme.labelLarge,
                foregroundColor: theme.colorScheme.primary,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}
