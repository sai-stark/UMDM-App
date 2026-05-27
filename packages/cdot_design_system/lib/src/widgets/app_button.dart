import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import 'spring_scale_tap.dart';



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
/// Primary buttons use a brand gradient for a premium SaaS feel.
/// Loading replaces the label with a spinner but keeps the original width
/// so surrounding layout doesn't reflow.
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

    // Primary uses a custom gradient container — can't use FilledButton for this
    if (variant == AppButtonVariant.primary) {
      return _GradientButton(
        label: label,
        onPressed: disabled ? null : onPressed,
        size: size,
        leading: leading,
        loading: loading,
        expand: expand,
        semanticLabel: semanticLabel,
        theme: theme,
      );
    }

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
      height: 18,
      width: 18,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  ButtonStyle _styleFor(ThemeData theme) {
    // Pill-like radius for a modern SaaS feel
    const radius = BorderRadius.all(Radius.circular(10));
    final shape = const RoundedRectangleBorder(borderRadius: radius);

    final EdgeInsets padding = EdgeInsets.symmetric(
      horizontal: switch (size) {
        AppButtonSize.small => AppSpacing.sm,
        AppButtonSize.medium => AppSpacing.md + 4,
        AppButtonSize.large => AppSpacing.lg,
      },
    );

    switch (variant) {
      case AppButtonVariant.primary:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.brandPrimary,
          foregroundColor: AppColors.brandOnPrimary,
          disabledBackgroundColor: AppColors.brandPrimary.withValues(alpha: 0.4),
          disabledForegroundColor: AppColors.brandOnPrimary.withValues(alpha: 0.7),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          elevation: 0,
        );
      case AppButtonVariant.secondary:
        return OutlinedButton.styleFrom(
          foregroundColor: theme.colorScheme.primary,
          side: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.4),
            width: 1.5,
          ),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        );
      case AppButtonVariant.tertiary:
        return TextButton.styleFrom(
          foregroundColor: theme.colorScheme.primary,
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        );
      case AppButtonVariant.destructive:
        return FilledButton.styleFrom(
          backgroundColor: AppColors.danger,
          foregroundColor: AppColors.brandOnPrimary,
          disabledBackgroundColor: AppColors.danger.withValues(alpha: 0.4),
          disabledForegroundColor: AppColors.brandOnPrimary.withValues(alpha: 0.7),
          padding: padding,
          shape: shape,
          textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          elevation: 0,
        );
    }
  }
}

/// Internal gradient-painted primary button widget.
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.size,
    required this.theme,
    this.onPressed,
    this.leading,
    this.loading = false,
    this.expand = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonSize size;
  final IconData? leading;
  final bool loading;
  final bool expand;
  final String? semanticLabel;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final bool disabled = onPressed == null;
    const radius = BorderRadius.all(Radius.circular(10));
    final double height = size.height;

    final double hPad = switch (size) {
      AppButtonSize.small => AppSpacing.sm,
      AppButtonSize.medium => AppSpacing.md + 4,
      AppButtonSize.large => AppSpacing.lg,
    };

    final Widget content = loading
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[
                Icon(leading, size: 18, color: Colors.white),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );

    return Semantics(
      label: semanticLabel,
      button: true,
      enabled: !disabled,
      child: SpringScaleTap(
        onTap: onPressed,
        child: AnimatedOpacity(
          opacity: disabled ? 0.5 : 1.0,
          duration: const Duration(milliseconds: 150),
          child: Container(
            height: height,
            width: expand ? double.infinity : null,
            padding: EdgeInsets.symmetric(horizontal: hPad),
            decoration: BoxDecoration(
              gradient: disabled
                  ? null
                  : const LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              color: disabled ? AppColors.brandPrimary : null,
              borderRadius: radius,
              boxShadow: disabled
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.brandPrimary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: content,
          ),
        ),
      ),
    );
  }
}



