import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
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

/// What went wrong, kept as a value plus optional raw detail so the rendered
/// message follows the active locale rather than the one in effect when the
/// failure happened.
enum _HandoffError { notAnEnrollmentLink, couldNotOpen, launchThrew }

class _EnrollHandoffScreenState extends State<EnrollHandoffScreen> {
  Uri? _enrollUri;
  _HandoffError? _error;
  String? _errorDetail;
  bool _launching = false;

  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.payload.trim());
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      _enrollUri = uri;
      WidgetsBinding.instance.addPostFrameCallback((_) => _launch());
    } else {
      _error = _HandoffError.notAnEnrollmentLink;
    }
  }

  Future<void> _launch() async {
    final uri = _enrollUri;
    if (uri == null) return;
    setState(() {
      _launching = true;
      _error = null;
      _errorDetail = null;
    });
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!mounted) return;
      if (!ok) {
        setState(() => _error = _HandoffError.couldNotOpen);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _HandoffError.launchThrew;
        _errorDetail = e.toString();
      });
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  String? _errorMessage(AppLocalizations l10n) => switch (_error) {
        _HandoffError.notAnEnrollmentLink => l10n.handoffInvalidQr,
        _HandoffError.couldNotOpen => l10n.handoffCouldNotOpen,
        _HandoffError.launchThrew =>
          l10n.handoffFailed(_errorDetail ?? l10n.valueUnknown),
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    final errorMessage = _errorMessage(l10n);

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
                l10n.handoffHeading,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.handoffBody,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              _Step(number: 1, text: l10n.handoffStep1),
              _Step(number: 2, text: l10n.handoffStep2),
              _Step(number: 3, text: l10n.handoffStep3),

              const Spacer(),

              if (errorMessage != null) ...[
                AppErrorView(
                  title: l10n.handoffErrorTitle,
                  message: errorMessage,
                  retryLabel: l10n.actionTryAgain,
                  onRetry: _enrollUri == null ? null : _launch,
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              if (_enrollUri != null)
                AppButton(
                  label: _launching
                      ? l10n.handoffOpening
                      : l10n.handoffOpenSetup,
                  onPressed: _launching ? null : _launch,
                  size: AppButtonSize.large,
                  expand: true,
                ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: l10n.handoffChooseAnother,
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
