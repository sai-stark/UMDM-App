import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/enrollment_payload.dart';
import '../services/work_profile_provisioning_service.dart';

/// Turns a scanned or typed enrollment payload into a real work profile.
///
/// An app cannot enroll a device itself, so this screen hands the job to the
/// platform by whichever route the payload supports:
///
///   1. **Direct**: when the QR carried the full provisioning bundle, Android's
///      own work profile setup is started with the enrollment token in it.
///   2. **Browser**: otherwise the enrollment URL is opened, and Google's page
///      installs Android Device Policy, which picks the token up from there.
///
/// Both end in the same place: the work profile is created, the managed copy of
/// this app is installed inside it, and that copy enrols silently from its
/// managed configuration.
class EnrollHandoffScreen extends StatefulWidget {
  const EnrollHandoffScreen({
    super.key,
    required this.payload,
    required this.onCancel,
    this.provisioningService = const WorkProfileProvisioningService(),
  });

  /// The raw decoded QR text, or the code the user typed.
  final String payload;

  /// Returns to the enrollment method picker.
  final VoidCallback onCancel;

  /// Seam for tests; the default talks to the platform channel.
  final WorkProfileProvisioningService provisioningService;

  @override
  State<EnrollHandoffScreen> createState() => _EnrollHandoffScreenState();
}

/// What went wrong, kept as a value plus optional raw detail so the rendered
/// message follows the active locale rather than the one in effect when the
/// failure happened.
enum _HandoffError { notAnEnrollmentLink, couldNotOpen, launchThrew }

class _EnrollHandoffScreenState extends State<EnrollHandoffScreen> {
  EnrollmentPayload? _enrollment;
  _HandoffError? _error;
  String? _errorDetail;
  bool _launching = false;

  @override
  void initState() {
    super.initState();
    final EnrollmentPayload? parsed =
        EnrollmentPayload.tryParse(widget.payload);
    if (parsed == null) {
      _error = _HandoffError.notAnEnrollmentLink;
      return;
    }
    _enrollment = parsed;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final EnrollmentPayload? enrollment = _enrollment;
    if (enrollment == null) return;
    setState(() {
      _launching = true;
      _error = null;
      _errorDetail = null;
    });
    try {
      // Direct provisioning first, since it skips the browser entirely. It
      // reports an outcome rather than throwing when the device cannot take a
      // work profile, which is exactly when the URL route is still worth
      // trying.
      final WorkProfileProvisioningOutcome outcome =
          await widget.provisioningService.start(enrollment);
      if (!mounted) return;
      // Done, or deliberately abandoned. Pushing someone who just declined the
      // platform's consent screen into a browser would only repeat the ask.
      if (outcome == WorkProfileProvisioningOutcome.provisioned ||
          outcome == WorkProfileProvisioningOutcome.cancelled) {
        return;
      }

      final bool ok = await launchUrl(
        enrollment.enrollmentUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!ok) setState(() => _error = _HandoffError.couldNotOpen);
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
    final String? errorMessage = _errorMessage(l10n);
    final EnrollmentPayload? enrollment = _enrollment;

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
                      AppIcons.back,
                      size: 20,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    const Icon(
                      AppIcons.adminPolicy,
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

                    // What the code actually said, so the user can check it
                    // against what IT told them before consenting. Only fields
                    // the payload carried are shown.
                    if (enrollment != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _ScannedSummary(enrollment: enrollment),
                    ],
                  ],
                ),
              ),

              if (errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppErrorView(
                  title: l10n.handoffErrorTitle,
                  message: errorMessage,
                  retryLabel: l10n.actionTryAgain,
                  onRetry: enrollment == null ? null : _start,
                ),
              ],
              const SizedBox(height: AppSpacing.md),

              if (enrollment != null)
                AppButton(
                  label:
                      _launching ? l10n.handoffOpening : l10n.handoffOpenSetup,
                  onPressed: _launching ? null : _start,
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

/// Quiet read-back of the enrollment the QR described.
class _ScannedSummary extends StatelessWidget {
  const _ScannedSummary({required this.enrollment});

  final EnrollmentPayload enrollment;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final String? wifi = enrollment.wifiSsid;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.handoffScannedTitle,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SummaryRow(
            label: l10n.handoffTokenLabel,
            value: enrollment.token,
            monospace: true,
          ),
          if (wifi != null)
            _SummaryRow(label: l10n.handoffWifiLabel, value: wifi),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures:
                    monospace ? const [FontFeature.tabularFigures()] : null,
              ),
            ),
          ),
        ],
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
