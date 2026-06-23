import 'package:cdot_design_system/cdot_design_system.dart';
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

class _EnrollUrlScreenState extends State<EnrollUrlScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Enter the enrollment URL provided by IT.');
      return;
    }
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() {
        _error = 'That doesn\'t look like a valid enrollment URL — it should '
            'start with https://';
      });
      return;
    }
    setState(() => _error = null);
    widget.onSubmit(value);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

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
                'Enter enrollment URL',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Paste the enrollment URL your IT team sent you. We\'ll hand it '
                'to Android to set up your secure work profile.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              AppTextField(
                label: 'Enrollment URL',
                controller: _controller,
                hintText: 'https://enterprise.google.com/android/enroll?et=…',
                errorText: _error,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                enableClearButton: true,
                prefixIcon: Icons.link,
                autofillHints: const [AutofillHints.url],
                onSubmitted: (_) => _submit(),
              ),

              const Spacer(),

              AppButton(
                label: 'Start enrollment',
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
