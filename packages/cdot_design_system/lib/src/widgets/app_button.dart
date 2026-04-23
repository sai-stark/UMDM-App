import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';

enum AppButtonVariant { primary, secondary, tertiary, destructive }

enum AppButtonSize {
  small(40),
  medium(48),
  large(56);

  const AppButtonSize(this.height);
  final double height;
}

/// Consistent button used everywhere. Prefer this over raw Material buttons.
///
/// * Loading replaces the label with a spinner but keeps the original width
///   so surrounding layout doesn't reflow.
/// * Disabled state is announced via `Semantics(enabled: false)`.
/// * An optional [leading] icon is placed before the label; it is not exposed
///   to assistive tech because the label is already descriptive.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.leading,
    this.loading = false,
    this.expand = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? leading;
  final bool loading;
  final bool expand;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final bool disabled = onPressed == null || loading;
    final ThemeData theme = Theme.of(context);

    final ButtonStyle style = _styleFor(theme);

    final Widget content = loading
        ? _spinner(context)
        : _labelContent(context);

    final Widget button = switch (variant) {
      AppButtonVariant.primary => FilledButton(
          style: style,
          onPressed: disabled ? null : onPressed,
          child: content,
        ),
      AppButtonVariant.secondary => OutlinedButton(
          style: style,
          onPressed: disabled ? null : onPressed,
          child: content,
        ),
      AppButtonVariant.tertiary => TextButton(
          style: style,
          onPressed: disabled ? null : onPressed,
          child: content,
        ),
      AppButtonVariant.destructive => FilledButton(
          style: style,
          onPressed: disabled ? null : onPressed,
          child: content,
        ),
    };

    final Widget sized = SizedBox(
      height: size.height,
      width: expand ? double.infinity : null,
      child: button,
    );

    return Semantics(
      label: semanticLabel,
      button: true,
      enabled: !disabled,
      child: sized,
    );
  }

  Widget _labelContent(BuildContext context) {
    if (leading == null) return Text(label);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: Icon(leading, size: 18)),
        const SizedBox(width: AppSpacing.xs),
        Text(label),
      ],
    );
  }

  Widget _spinner(BuildContext context) {
    final Color color = switch (variant) {
      AppButtonVariant.primary ||
      AppButtonVariant.destructive =>
        AppColors.brandOnPrimary,
      AppButtonVariant.secondary || AppButtonVariant.tertiary =>
        Theme.of(context).colorScheme.primary,
    };
    return SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  ButtonStyle _styleFor(ThemeData theme) {
    final EdgeInsets padding = EdgeInsets.symmetric(
      horizontal: switch (size) {
        AppButtonSize.small => AppSpacing.sm,
        AppButtonSize.medium => AppSpacing.md,
        AppButtonSize.large => AppSpacing.lg,
      },
    );
    final RoundedRectangleBorder shape = const RoundedRectangleBorder(
      borderRadius: AppRadii.mediumAll,
    );
    switch (variant) {
      case AppButtonVariant.primary:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.brandPrimary,
          foregroundColor: AppColors.brandOnPrimary,
          disabledBackgroundColor: AppColors.brandPrimary.withValues(alpha: 0.5),
          disabledForegroundColor:
              AppColors.brandOnPrimary.withValues(alpha: 0.8),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge,
        );
      case AppButtonVariant.secondary:
        return OutlinedButton.styleFrom(
          foregroundColor: theme.colorScheme.primary,
          side: BorderSide(color: theme.colorScheme.outline),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge,
        );
      case AppButtonVariant.tertiary:
        return TextButton.styleFrom(
          foregroundColor: theme.colorScheme.primary,
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge,
        );
      case AppButtonVariant.destructive:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.danger,
          foregroundColor: AppColors.brandOnPrimary,
          disabledBackgroundColor: AppColors.danger.withValues(alpha: 0.5),
          disabledForegroundColor:
              AppColors.brandOnPrimary.withValues(alpha: 0.8),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge,
        );
    }
  }
}
