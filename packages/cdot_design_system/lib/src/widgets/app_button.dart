import 'package:flutter/material.dart';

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
/// Every variant resolves its colours through the [ColorScheme] so the brand
/// pair inverts correctly between themes. Loading replaces the label with a
/// spinner but keeps the original width so surrounding layout doesn't reflow.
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = switch (variant) {
      AppButtonVariant.primary => scheme.onPrimary,
      AppButtonVariant.destructive => scheme.onError,
      AppButtonVariant.secondary || AppButtonVariant.tertiary => scheme.primary,
    };
    return SizedBox(
      height: 18,
      width: 18,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  ButtonStyle _styleFor(ThemeData theme) {
    const shape = RoundedRectangleBorder(borderRadius: AppRadii.cardAll);

    final EdgeInsets padding = EdgeInsets.symmetric(
      horizontal: switch (size) {
        AppButtonSize.small => AppSpacing.sm,
        AppButtonSize.medium => AppSpacing.md + 4,
        AppButtonSize.large => AppSpacing.lg,
      },
    );

    switch (variant) {
      // Flat, not gradient. Every primary button in the app used to be a
      // hardcoded indigo gradient with a coloured glow — three of the
      // anti-references in `.impeccable.md` in one widget, and the single
      // biggest reason the app read as generic. The brand pair comes from the
      // scheme so it inverts correctly in dark.
      case AppButtonVariant.primary:
        return FilledButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: theme.colorScheme.onPrimary,
          disabledBackgroundColor:
              theme.colorScheme.primary.withValues(alpha: 0.4),
          disabledForegroundColor:
              theme.colorScheme.onPrimary.withValues(alpha: 0.7),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge,
          elevation: 0,
        );
      case AppButtonVariant.secondary:
        // The outline is a control boundary, so it comes from `outline` at
        // 3:1 rather than a translucent brand tint that measured below 2:1.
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
          backgroundColor: theme.colorScheme.error,
          foregroundColor: theme.colorScheme.onError,
          disabledBackgroundColor:
              theme.colorScheme.error.withValues(alpha: 0.4),
          disabledForegroundColor:
              theme.colorScheme.onError.withValues(alpha: 0.7),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge,
          elevation: 0,
        );
    }
  }
}
