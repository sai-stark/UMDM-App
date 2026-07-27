import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

/// Manual enrollment entry: the user types the enrollment URL their IT team
/// provided. On submit the URL is passed to [onSubmit], which launches the
/// Android Device Policy provisioning flow (the same path a scanned QR code
/// takes) — the app itself never enrolls the device, it only hands the URL to
/// the OS to create the work profile.
class EnrollUrlScreen extends StatefulWidget {
  const EnrollUrlScreen({
    super.key,
    required this.onSubmit,
    required this.onCancel,
  });

  /// Called with the validated enrollment URL the user entered.
  final ValueChanged<String> onSubmit;

  /// Returns to the enrollment method picker.
  final VoidCallback onCancel;

  @override
  State<EnrollUrlScreen> createState() => _EnrollUrlScreenState();
}

/// Why the entered URL was rejected. Held as a value rather than a rendered
/// string so the message re-resolves if the language changes while it is shown.
enum _UrlError { empty, malformed }

class _EnrollUrlScreenState extends State<EnrollUrlScreen> {
  final TextEditingController _controller = TextEditingController();
  _UrlError? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = _UrlError.empty);
      return;
    }
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() => _error = _UrlError.malformed);
      return;
    }
    setState(() => _error = null);
    widget.onSubmit(value);
  }

  String? _errorText(AppLocalizations l10n) => switch (_error) {
        _UrlError.empty => l10n.enrollUrlErrorEmpty,
        _UrlError.malformed => l10n.enrollUrlErrorInvalid,
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;

    return AppScaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: widget.onCancel,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: AppRadii.smallAll,
                    ),
                    child: Icon(
                      Icons.arrow_back,
                      size: 20,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              const Icon(
                Icons.link_rounded,
                size: 48,
                color: AppColors.brandPrimary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.enrollUrlHeading,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.enrollUrlBody,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              AppTextField(
                label: l10n.enrollUrlLabel,
                controller: _controller,
                hintText: l10n.enrollUrlHint,
                errorText: _errorText(l10n),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                enableClearButton: true,
                prefixIcon: Icons.link,
                autofillHints: const [AutofillHints.url],
                onSubmitted: (_) => _submit(),
              ),

              const Spacer(),

              AppButton(
                label: l10n.enrollUrlStart,
                onPressed: _submit,
                size: AppButtonSize.large,
                expand: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
