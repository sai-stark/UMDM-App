import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Hands a scanned Android Management API enrollment URL off to the operating
/// system so Google's **Android Device Policy** performs the real work-profile
/// provisioning. A normal app cannot enroll the device itself — it can only
/// launch the enrollment URL and let the OS take over. Once the work profile is
/// created the managed app is reinstalled inside it and enrols silently via
/// managed configuration.
class EnrollHandoffScreen extends StatefulWidget {
  const EnrollHandoffScreen({
    super.key,
    required this.payload,
    required this.onCancel,
  });

  /// The decoded QR payload — expected to be an `https://…enroll?et=<token>` URL.
  final String payload;

  /// Returns to the enrollment method picker.
  final VoidCallback onCancel;

  @override
  State<EnrollHandoffScreen> createState() => _EnrollHandoffScreenState();
}

class _EnrollHandoffScreenState extends State<EnrollHandoffScreen> {
  Uri? _enrollUri;
  String? _error;
  bool _launching = false;

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.payload.trim());
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      _enrollUri = uri;
      WidgetsBinding.instance.addPostFrameCallback((_) => _launch());
    } else {
      _error =
          'This QR is not a work-profile enrollment link. Fully-managed device '
          'codes can only be used during the Android setup wizard after a '
          'factory reset.';
    }
  }

  Future<void> _launch() async {
    final uri = _enrollUri;
    if (uri == null) return;
    setState(() {
      _launching = true;
      _error = null;
    });
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      if (!ok) {
        setState(
          () => _error =
              'Couldn\'t open the Android enrollment flow. Make sure Android '
              'Device Policy is available, then try again.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Failed to start enrollment: $e');
    } finally {
      if (mounted) setState(() => _launching = false);
    }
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
                Icons.admin_panel_settings_outlined,
                size: 48,
                color: AppColors.brandPrimary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Finish enrollment in Android',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'We handed your enrollment code to Android Device Policy, which '
                'will create your secure work profile.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              const _Step(
                number: 1,
                text: 'Follow the on-screen Android setup to create the work '
                    'profile.',
              ),
              const _Step(
                number: 2,
                text: 'The managed app reinstalls automatically inside the '
                    'work profile.',
              ),
              const _Step(
                number: 3,
                text: 'Open the app from your work profile — it enrols and '
                    'signs you in automatically.',
              ),

              const Spacer(),

              if (_error != null) ...[
                AppErrorView(
                  title: 'Could not start enrollment',
                  message: _error!,
                  retryLabel: 'Try again',
                  onRetry: _enrollUri == null ? null : _launch,
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              if (_enrollUri != null)
                AppButton(
                  label: _launching ? 'Opening…' : 'Open Android setup',
                  onPressed: _launching ? null : _launch,
                  size: AppButtonSize.large,
                  expand: true,
                ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Choose another method',
                onPressed: widget.onCancel,
                variant: AppButtonVariant.secondary,
                expand: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: theme.textTheme.labelMedium?.copyWith(
                color: AppColors.brandPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(text, style: theme.textTheme.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}
