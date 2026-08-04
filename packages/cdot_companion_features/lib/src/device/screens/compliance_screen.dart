import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/device_presentation.dart';
import '../../common/widgets/async_body.dart';
import '../../common/widgets/dossier.dart';
import '../../profile/models/android_profile.dart';
import '../../profile/state/profile_providers.dart';
import '../models/device_summary.dart';
import '../state/device_summary_providers.dart';

/// Compliance verdict for this device, derived from the live UEM summary —
/// the overall posture plus any non-compliance details the backend reported.
class ComplianceScreen extends ConsumerWidget {
  const ComplianceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final summaryAsync = ref.watch(deviceSummaryProvider);
    return AppScaffold(
      appBar: AppAppBar(title: l10n.complianceTitle),
      body: RefreshIndicator(
        onRefresh: () => retryDeviceData(ref),
        child: AsyncBody<DeviceSummary>(
          value: summaryAsync,
          fallbackTitle: l10n.complianceErrorTitle,
          onRetry: () => retryDeviceData(ref),
          builder: (summary) => _Body(
            summary: summary,
            appNames: <String, String>{
              for (final app in ref
                      .watch(deviceProfileProvider)
                      .valueOrNull
                      ?.applications ??
                  const <ApplicationPolicy>[])
                if (app.packageName != null && app.applicationName != null)
                  app.packageName!: app.applicationName!,
            },
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.summary, required this.appNames});
  final DeviceSummary summary;

  /// Package name → friendly app name, from the management profile's catalog
  /// (which, unlike the on-device installed-apps list, still names an app
  /// that's flagged precisely because it *isn't* installed).
  final Map<String, String> appNames;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final posture = summaryPosture(l10n, summary);
    final issues = summary.nonCompliance;

    int step = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        reveal(
          PostureBanner(
            tone: posture.tone,
            icon: posture.icon,
            title: posture.title,
            detail: posture.detail,
          ),
        ),
        if (issues.isEmpty)
          reveal(
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xl),
              child: _AllClear(),
            ),
          )
        else ...[
          const SizedBox(height: AppSpacing.xl),
          reveal(
            SectionRule(label: l10n.complianceDetailsCount(issues.length)),
          ),
          const SizedBox(height: AppSpacing.xs),
          reveal(_IssueList(details: issues, appNames: appNames)),
        ],
      ],
    );
  }
}

class _AllClear extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const Icon(
          Icons.verified_user_rounded,
          size: 44,
          color: AppColors.success,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          context.l10n.complianceNoIssuesTitle,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          context.l10n.complianceNoIssuesBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _IssueList extends StatelessWidget {
  const _IssueList({required this.details, required this.appNames});
  final List<NonComplianceDetail> details;
  final Map<String, String> appNames;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (int i = 0; i < details.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              color: theme.colorScheme.outline.withValues(alpha: 0.12),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        details[i].settingName == null
                            ? context.l10n.specSetting
                            : prettyToken(details[i].settingName!),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        [
                          if (details[i].nonComplianceReason != null)
                            prettyToken(details[i].nonComplianceReason!),
                          if (details[i].packageName != null)
                            appNames[details[i].packageName!] ??
                                details[i].packageName!,
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
