import 'package:flutter/material.dart';

import '../tokens/app_elevation.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';
import 'spring_scale_tap.dart';

enum AppCardVariant { elevated, outlined }

enum AppCardPadding {
  compact(EdgeInsets.all(AppSpacing.sm)),
  standard(EdgeInsets.all(AppSpacing.md)),
  comfortable(EdgeInsets.all(AppSpacing.lg));

  const AppCardPadding(this.value);
  final EdgeInsets value;
}

class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    super.key,
    this.variant = AppCardVariant.outlined,
    this.padding = AppCardPadding.standard,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final AppCardVariant variant;
  final AppCardPadding padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    final BoxDecoration decoration = BoxDecoration(
      color: theme.colorScheme.surface,
      borderRadius: AppRadii.cardAll,
      border: variant == AppCardVariant.outlined
          ? Border.all(
              color: isDark
                  ? theme.colorScheme.outline.withValues(alpha: 0.5)
                  : theme.colorScheme.outline,
            )
          : null,
      boxShadow: variant == AppCardVariant.elevated
          ? (isDark
              ? AppElevation.cardShadowDark()
              : AppElevation.cardShadowLight())
          : null,
    );

    final Widget cardContent = Padding(
      padding: padding.value,
      child: child,
    );

    if (onTap == null) {
      return Semantics(
        container: true,
        label: semanticLabel,
        child: DecoratedBox(
          decoration: decoration,
          child: cardContent,
        ),
      );
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      child: SpringScaleTap(
        onTap: onTap,
        child: DecoratedBox(
          decoration: decoration,
          child: Material(
            color: Colors.transparent,
            borderRadius: AppRadii.cardAll,
            child: InkWell(
              onTap: onTap,
              borderRadius: AppRadii.cardAll,
              child: cardContent,
            ),
          ),
        ),
      ),
    );
  }
}
