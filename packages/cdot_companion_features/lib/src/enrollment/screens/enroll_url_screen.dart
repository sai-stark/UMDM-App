import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

import '../models/enrollment_payload.dart';

/// Manual enrollment entry for when the QR code cannot be scanned: the user
/// types whichever form of the enrollment their IT team sent them, be it the
/// full enrollment link or the token on its own.
///
/// On submit the text is passed to [onSubmit], which takes the same handoff
/// path as a scanned QR code. The app itself never enrolls the device; it hands
/// the enrollment to Android, which creates the work profile.
class EnrollUrlScreen extends StatefulWidget {
  const EnrollUrlScreen({
    super.key,
    required this.onSubmit,
    required this.onCancel,
  });

  /// Called with the validated enrollment text the user entered.
  final ValueChanged<String> onSubmit;

  /// Returns to the enrollment method picker.
  final VoidCallback onCancel;

  @override
  State<EnrollUrlScreen> createState() => _EnrollUrlScreenState();
}

/// Why the entered text was rejected. Held as a value rather than a rendered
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
    // Accepts every shape a console hands out: the enrollment link, the token
    // on its own, or the provisioning JSON pasted from a ticket.
    if (EnrollmentPayload.tryParse(value) == null) {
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
