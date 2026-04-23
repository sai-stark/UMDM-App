import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Text field with explicit label above the field, helper/error text, a
/// required-field asterisk, password reveal, and clear button.
///
/// Error announcements: when [errorText] is set we wrap the field in a
/// `Semantics(liveRegion: true)` so screen readers speak the error on change.
class AppTextField extends StatefulWidget {
  const AppTextField({
    required this.label,
    super.key,
    this.controller,
    this.initialValue,
    this.hintText,
    this.helperText,
    this.errorText,
    this.required = false,
    this.obscureText = false,
    this.enableClearButton = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.maxLength,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.prefixIcon,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final bool required;
  final bool obscureText;
  final bool enableClearButton;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final int? maxLength;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final IconData? prefixIcon;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late final TextEditingController _controller = widget.controller ??
      TextEditingController(text: widget.initialValue ?? '');
  bool _obscured = false;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    setState(() {}); // refresh clear button visibility
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool hasError = widget.errorText != null;

    final Widget label = RichText(
      text: TextSpan(
        text: widget.label,
        style: theme.textTheme.labelLarge,
        children: [
          if (widget.required)
            TextSpan(
              text: ' *',
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: AppColors.brandAccent),
              semanticsLabel: ', required',
            ),
        ],
      ),
    );

    final Widget? suffix = _buildSuffix(theme);

    final Widget field = TextField(
      controller: _controller,
      obscureText: _obscured,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      maxLength: widget.maxLength,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      enabled: widget.enabled,
      inputFormatters: widget.inputFormatters,
      decoration: InputDecoration(
        hintText: widget.hintText,
        prefixIcon:
            widget.prefixIcon != null ? Icon(widget.prefixIcon) : null,
        suffixIcon: suffix,
        counterText: '',
        errorText: null, // We render error below manually for a11y control.
      ),
    );

    return Semantics(
      label: widget.label,
      textField: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label,
          const SizedBox(height: AppSpacing.xs),
          field,
          if (hasError) ...[
            const SizedBox(height: AppSpacing.xxs),
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 16,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      widget.errorText!,
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (widget.helperText != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              widget.helperText!,
              style: theme.textTheme.labelMedium,
            ),
          ],
        ],
      ),
    );
  }

  Widget? _buildSuffix(ThemeData theme) {
    final List<Widget> children = [];
    if (widget.enableClearButton && _controller.text.isNotEmpty) {
      children.add(
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Clear',
          onPressed: () => _controller.clear(),
        ),
      );
    }
    if (widget.obscureText) {
      children.add(
        IconButton(
          icon: Icon(_obscured ? Icons.visibility : Icons.visibility_off),
          tooltip: _obscured ? 'Show password' : 'Hide password',
          onPressed: () => setState(() => _obscured = !_obscured),
        ),
      );
    }
    if (children.isEmpty) return null;
    if (children.length == 1) return children.first;
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}
