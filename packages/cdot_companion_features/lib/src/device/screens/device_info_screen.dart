import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../common/device_presentation.dart';
import '../../common/error_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../models/device_summary.dart';
import '../state/device_providers.dart';
import '../state/device_summary_providers.dart';

/// The device hub — real compliance posture and instrument strip from the UEM
/// summary, then options grouped by intent: **Reports** (detailed dossiers),
/// **Details** (enrollment & network facts) and **Tools** (location, debug).
class DeviceInfoScreen extends ConsumerWidget {
  const DeviceInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final summaryAsync = ref.watch(deviceSummaryProvider);
    final debugMode = ref.watch(mdmConfigProvider).value?.debugMode ?? false;

    return AppScaffold(
      appBar: AppAppBar(title: l10n.deviceScreenTitle),
      body: RefreshIndicator(
        onRefresh: () => retryDeviceData(ref),
        child: summaryAsync.when(
          loading: () => AppLoadingView(
            shape: LoadingShape.dossier,
            semanticsLabel: l10n.commonLoading,
          ),
          error: (e, _) => ErrorPresentation.view(
            l10n,
            e,
            fallbackTitle: l10n.deviceErrorTitle,
            onRetry: () => retryDeviceData(ref),
          ),
          data: (summary) => _Body(summary: summary, debugMode: debugMode),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.summary, required this.debugMode});
  final DeviceSummary summary;
  final bool debugMode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final posture = summaryPosture(l10n, summary);
    final metrics = summaryMetrics(l10n, summary);
    final network = summary.network;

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
          DossierMasthead(
            eyebrow: l10n.deviceEyebrowManaged,
            title: deviceTitle(l10n, summary),
            subtitle: _subtitle(summary),
            statusTone: posture.tone,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        reveal(
          SpringScaleTap(
            onTap: () => context.push(RouteNames.deviceCompliance),
            child: PostureBanner(
              tone: posture.tone,
              icon: posture.icon,
              title: posture.title,
              detail: posture.detail,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        if (metrics.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          reveal(MetricStrip(metrics: metrics)),
        ],

        // ── Reports ─────────────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(SectionRule(label: l10n.sectionReports)),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          DossierGroup(
            children: [
              DossierNavRow(
                icon: Icons.description_rounded,
                title: l10n.rowDeviceSummaryTitle,
                subtitle: l10n.rowDeviceSummarySubtitle,
                onTap: () => context.push(RouteNames.deviceSummary),
              ),
              DossierNavRow(
                icon: Icons.shield_rounded,
                title: l10n.rowManagementProfileTitle,
                subtitle: l10n.rowManagementProfileSubtitle,
                onTap: () => context.push(RouteNames.deviceProfile),
              ),
            ],
          ),
        ),

        // ── Details ─────────────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(SectionRule(label: l10n.sectionDetails)),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          SpecList(
            items: [
              if (summary.serialNo != null)
                Spec(l10n.specSerial, summary.serialNo!, mono: true),
              if (summary.enrollmentTime != null)
                Spec(
                  l10n.specEnrolled,
                  DateFormat.yMMMMd(l10n.localeName)
                      .format(summary.enrollmentTime!),
                ),
              if (summary.ownership != null)
                Spec(l10n.specOwnership, prettyToken(summary.ownership!)),
              if (summary.managementMode != null)
                Spec(l10n.specManagement, prettyToken(summary.managementMode!)),
              if (summary.policyShortName != null)
                Spec(l10n.specPolicy, summary.policyShortName!),
              if (network?.networkOperatorName != null)
                Spec(l10n.specOperator, network!.networkOperatorName!),
              if (network?.imei != null)
                Spec(l10n.specImei, network!.imei!, mono: true),
            ],
          ),
        ),

        // ── Tools ───────────────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(SectionRule(label: l10n.sectionTools)),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          DossierGroup(
            children: [
              DossierNavRow(
                icon: Icons.location_on_rounded,
                title: l10n.rowGeotrackingTitle,
                subtitle: l10n.rowGeotrackingSubtitle,
                tone: DossierTone.info,
                onTap: () => context.push('/device/info/tracking'),
              ),
              DossierNavRow(
                icon: Icons.verified_user_rounded,
                title: l10n.rowComplianceTitle,
                subtitle: l10n.rowComplianceSubtitle,
                tone: DossierTone.success,
                onTap: () => context.push(RouteNames.deviceCompliance),
              ),
              if (debugMode)
                DossierNavRow(
                  icon: Icons.tune_rounded,
                  title: l10n.rowEmmConfigTitle,
                  subtitle: l10n.rowEmmConfigSubtitle,
                  tone: DossierTone.neutral,
                  onTap: () => context.push('/device/info/debug-config'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _subtitle(DeviceSummary s) => [
        if (s.androidVersion != null) 'Android ${s.androidVersion}',
        if (s.apiLevel != null) 'API ${s.apiLevel}',
        if (s.ownership != null) prettyToken(s.ownership!),
      ].join('  ·  ');
}
