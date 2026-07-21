import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../common/device_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../models/device_summary.dart';
import '../services/uemb_api_client.dart';
import '../state/device_providers.dart';
import '../state/device_summary_providers.dart';

/// The device hub — real compliance posture and instrument strip from the UEM
/// summary, then options grouped by intent: **Reports** (detailed dossiers),
/// **Details** (enrollment & network facts) and **Tools** (location, debug).
class DeviceInfoScreen extends ConsumerWidget {
  const DeviceInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(deviceSummaryProvider);
    final debugMode = ref.watch(mdmConfigProvider).value?.debugMode ?? false;

    return AppScaffold(
      appBar: const AppAppBar(title: 'Device'),
      body: summaryAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: DeviceIdentityException.titleFor(e, 'Could not load device info'),
          message: e.toString(),
          onRetry: () => ref.invalidate(deviceSummaryProvider),
        ),
        data: (summary) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(deviceSummaryProvider),
          child: _Body(summary: summary, debugMode: debugMode),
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
    final posture = summaryPosture(summary);
    final metrics = summaryMetrics(summary);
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
            eyebrow: 'Managed device',
            title: deviceTitle(summary),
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
        reveal(const SectionRule(label: 'Reports')),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          DossierGroup(
            children: [
              DossierNavRow(
                icon: Icons.description_rounded,
                title: 'Device summary',
                subtitle: 'Full hardware, OS & compliance report',
                onTap: () => context.push(RouteNames.deviceSummary),
              ),
              DossierNavRow(
                icon: Icons.shield_rounded,
                title: 'Management profile',
                subtitle: 'Policies, apps & restrictions from IT',
                onTap: () => context.push(RouteNames.deviceProfile),
              ),
            ],
          ),
        ),

        // ── Details ─────────────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(const SectionRule(label: 'Details')),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          SpecList(
            items: [
              if (summary.serialNo != null)
                Spec('Serial', summary.serialNo!, mono: true),
              if (summary.enrollmentTime != null)
                Spec(
                  'Enrolled',
                  DateFormat.yMMMMd().format(summary.enrollmentTime!),
                ),
              if (summary.ownership != null)
                Spec('Ownership', prettyToken(summary.ownership!)),
              if (summary.managementMode != null)
                Spec('Management', prettyToken(summary.managementMode!)),
              if (summary.policyShortName != null)
                Spec('Policy', summary.policyShortName!),
              if (network?.networkOperatorName != null)
                Spec('Operator', network!.networkOperatorName!),
              if (network?.imei != null)
                Spec('IMEI', network!.imei!, mono: true),
            ],
          ),
        ),

        // ── Tools ───────────────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(const SectionRule(label: 'Tools')),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          DossierGroup(
            children: [
              DossierNavRow(
                icon: Icons.location_on_rounded,
                title: 'Geotracking',
                subtitle: 'Verify real-time coordinates',
                tone: DossierTone.info,
                onTap: () => context.push('/device/info/tracking'),
              ),
              DossierNavRow(
                icon: Icons.verified_user_rounded,
                title: 'Compliance',
                subtitle: 'Checks against your policy',
                tone: DossierTone.success,
                onTap: () => context.push(RouteNames.deviceCompliance),
              ),
              if (debugMode) ...[
                DossierNavRow(
                  icon: Icons.tune_rounded,
                  title: 'EMM config',
                  subtitle: 'Inspect corporate restrictions',
                  tone: DossierTone.neutral,
                  onTap: () => context.push('/device/info/debug-config'),
                ),
                DossierNavRow(
                  icon: Icons.network_ping_rounded,
                  title: 'Network logs',
                  subtitle: 'Raw payloads & connection history',
                  tone: DossierTone.neutral,
                  onTap: () => context.push('/device/info/network-logs'),
                ),
              ],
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
