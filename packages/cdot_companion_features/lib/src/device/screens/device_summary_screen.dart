import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../common/widgets/dossier.dart';
import '../models/device_summary.dart';
import '../services/uemb_api_client.dart';
import '../state/device_summary_providers.dart';

/// The device, as the UEM backend sees it — rendered as an editorial "device
/// report": posture up top, live instrument readings, then numbered spec
/// sections for identity, software, network and compliance.
class DeviceSummaryScreen extends ConsumerWidget {
  const DeviceSummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final summaryAsync = ref.watch(deviceSummaryProvider);

    return AppScaffold(
      appBar: AppAppBar(title: l10n.deviceSummaryTitle),
      body: summaryAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title:
              DeviceIdentityException.titleFor(e, l10n.deviceSummaryErrorTitle),
          message: e.toString(),
          retryLabel: l10n.actionRetry,
          onRetry: () => ref.invalidate(deviceSummaryProvider),
        ),
        data: (d) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(deviceSummaryProvider),
          child: _Report(summary: d),
        ),
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.summary});
  final DeviceSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final model = summary.model;
    final software = summary.software;
    final network = summary.network;

    // Continuous top-to-bottom stagger + running section numbers.
    int step = 0;
    int sectionNo = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );
    Widget section(String label, Widget child) {
      sectionNo++;
      final int n = sectionNo;
      return reveal(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionRule(index: n, label: label),
              const SizedBox(height: AppSpacing.xs),
              child,
            ],
          ),
        ),
      );
    }

    final manufacturer = prettyToken(model?.manufacturer ?? '');
    final title = [manufacturer, model?.modelName]
        .where((e) => e != null && e.isNotEmpty)
        .join(' ')
        .trim();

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
            eyebrow: l10n.deviceSummaryEyebrow,
            title: title.isEmpty ? l10n.deviceScreenTitle : title,
            subtitle: _subtitle(summary),
            statusTone: (summary.status ?? '').toUpperCase() == 'ONLINE'
                ? DossierTone.success
                : DossierTone.neutral,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        reveal(_posture(context, summary)),

        if (summary.memory != null || summary.power != null) ...[
          const SizedBox(height: AppSpacing.md),
          reveal(MetricStrip(metrics: _metrics(l10n, summary))),
        ],

        // ── 01 Identity ─────────────────────────────────────────────────
        section(
          l10n.sectionIdentity,
          SpecList(
            items: [
              Spec(
                l10n.specSerial,
                summary.serialNo ?? l10n.valueNone,
                mono: true,
              ),
              Spec(l10n.specDeviceId, summary.id, mono: true),
              if (model?.productName != null)
                Spec(l10n.specProduct, model!.productName!),
              if (model?.deviceType != null)
                Spec(l10n.specFormFactor, prettyToken(model!.deviceType!)),
            ],
          ),
        ),

        // ── 02 Enrollment ───────────────────────────────────────────────
        section(
          l10n.sectionEnrollment,
          SpecList(
            items: [
              if (summary.enrollmentTime != null)
                Spec(
                  l10n.specEnrolled,
                  DateFormat.yMMMMd(l10n.localeName)
                      .add_jm()
                      .format(summary.enrollmentTime!),
                ),
              if (summary.ownership != null)
                Spec(l10n.specOwnership, prettyToken(summary.ownership!)),
              if (summary.managementMode != null)
                Spec(l10n.specManagement, prettyToken(summary.managementMode!)),
              if (summary.policyShortName != null)
                Spec(l10n.specPolicy, summary.policyShortName!),
            ],
          ),
        ),

        // ── 03 Software ─────────────────────────────────────────────────
        if (software != null)
          section(
            l10n.sectionSoftware,
            SpecList(
              items: [
                if (software.androidBuildNumber != null)
                  Spec(
                    l10n.specBuild,
                    software.androidBuildNumber!,
                    mono: true,
                  ),
                if (software.securityPatchLevel != null)
                  Spec(l10n.specSecurityPatch, software.securityPatchLevel!),
                if (software.systemUpdateStatus != null)
                  Spec(
                    l10n.specSystemUpdate,
                    prettyToken(software.systemUpdateStatus!),
                  ),
                if (software.androidDevicePolicyVersionName != null)
                  Spec(
                    l10n.specPolicyApp,
                    software.androidDevicePolicyVersionName!,
                  ),
                if (software.bootloaderVersion != null)
                  Spec(
                    l10n.specBootloader,
                    software.bootloaderVersion!,
                    mono: true,
                  ),
                if (software.deviceKernelVersion != null)
                  Spec(
                    l10n.specKernel,
                    software.deviceKernelVersion!,
                    mono: true,
                  ),
                if (software.primaryLanguageCode != null)
                  Spec(l10n.specLanguage, software.primaryLanguageCode!),
              ],
            ),
          ),

        // ── 04 Network ──────────────────────────────────────────────────
        if (network != null)
          section(
            l10n.sectionNetwork,
            SpecList(
              items: [
                if (network.networkOperatorName != null)
                  Spec(l10n.specOperator, network.networkOperatorName!),
                if (network.imei != null)
                  Spec(l10n.specImei, network.imei!, mono: true),
                if (network.wifiMacAddress != null)
                  Spec(l10n.specWifiMac, network.wifiMacAddress!, mono: true),
              ],
            ),
          ),

        // ── SIM(s) ──────────────────────────────────────────────────────
        for (final sim in network?.sims ?? const <DeviceSimInfo>[])
          section(
            l10n.sectionSim(
              (sim.carrierName ?? l10n.valueUnknown).toUpperCase(),
            ),
            SpecList(
              items: [
                if (sim.activationState != null)
                  Spec(l10n.specActivation, prettyToken(sim.activationState!)),
                if (sim.configMode != null)
                  Spec(l10n.specConfig, prettyToken(sim.configMode!)),
                if (sim.iccId != null)
                  Spec(l10n.specIccid, sim.iccId!, mono: true),
              ],
            ),
          ),

        // ── Display ─────────────────────────────────────────────────────
        for (final display in summary.displays)
          section(
            l10n.sectionDisplay,
            SpecList(
              items: [
                Spec(
                  l10n.specResolution,
                  '${display.width ?? '?'} × ${display.height ?? '?'}',
                ),
                if (display.refreshRate != null)
                  Spec(
                    l10n.specRefreshRate,
                    l10n.unitHz('${display.refreshRate}'),
                  ),
                if (display.density != null)
                  Spec(l10n.specDensity, l10n.unitDpi('${display.density}')),
                if (display.state != null)
                  Spec(l10n.specState, prettyToken(display.state!)),
              ],
            ),
          ),

        // ── Compliance advisories ───────────────────────────────────────
        if (summary.nonCompliance.isNotEmpty)
          section(
            l10n.sectionComplianceNotes,
            _IssueList(details: summary.nonCompliance),
          ),
      ],
    );
  }

  String _subtitle(DeviceSummary s) {
    return [
      if (s.androidVersion != null) 'Android ${s.androidVersion}',
      if (s.apiLevel != null) 'API ${s.apiLevel}',
      if (s.ownership != null) prettyToken(s.ownership!),
    ].join('  ·  ');
  }

  Widget _posture(BuildContext context, DeviceSummary s) {
    final l10n = context.l10n;
    final int issues = s.nonCompliance.length;
    final bool compliant = s.policyCompliant ?? true;
    final Widget? tag = s.status == null
        ? null
        : DossierTag(
            label: prettyToken(s.status!),
            tone: s.status!.toUpperCase() == 'ONLINE'
                ? DossierTone.success
                : DossierTone.neutral,
          );

    if (compliant && issues == 0) {
      return PostureBanner(
        tone: DossierTone.success,
        icon: Icons.verified_user_rounded,
        title: l10n.postureSecureCompliant,
        detail: s.securityPosture != null
            ? l10n.postureMeetsPolicyWith(prettyToken(s.securityPosture!))
            : l10n.postureMeetsEveryRequirement,
        trailing: tag,
      );
    }
    if (compliant) {
      return PostureBanner(
        tone: DossierTone.info,
        icon: Icons.info_rounded,
        title: l10n.postureCompliantAdvisories(issues),
        detail: l10n.postureMinorNotesBelow,
        trailing: tag,
      );
    }
    return PostureBanner(
      tone: DossierTone.danger,
      icon: Icons.gpp_maybe_rounded,
      title: l10n.postureNotCompliant,
      detail: l10n.postureIssuesNeedAttention(issues),
      trailing: tag,
    );
  }

  List<DossierMetric> _metrics(AppLocalizations l10n, DeviceSummary s) {
    final metrics = <DossierMetric>[];
    final memory = s.memory;
    final power = s.power;

    if (memory != null) {
      if (memory.ramUsedPercent != null) {
        metrics.add(
          DossierMetric(
            icon: Icons.memory_rounded,
            label: l10n.metricRam,
            value: '${memory.ramUsedPercent}%',
            fraction: memory.ramUsedPercent! / 100,
            tone: memory.ramUsedPercent! > 85
                ? DossierTone.danger
                : DossierTone.brand,
            caption: memory.ramUsed != null && memory.totalRam != null
                ? '${_bytes(memory.ramUsed!)} / ${_bytes(memory.totalRam!)}'
                : null,
          ),
        );
      }
      final storage = memory.storageUsedFraction;
      if (storage != null) {
        metrics.add(
          DossierMetric(
            icon: Icons.storage_rounded,
            label: l10n.metricStorage,
            value: '${(storage * 100).round()}%',
            fraction: storage,
            tone: storage > 0.85 ? DossierTone.danger : DossierTone.brand,
            caption: memory.externalStorageTotal != null &&
                    memory.externalStorageFree != null
                ? '${_bytes(memory.externalStorageTotal! - memory.externalStorageFree!)} / ${_bytes(memory.externalStorageTotal!)}'
                : null,
          ),
        );
      }
    }

    if (power?.batteryLevel != null) {
      final level = power!.batteryLevel!;
      metrics.add(
        DossierMetric(
          icon: power.isCharging == true
              ? Icons.battery_charging_full_rounded
              : Icons.battery_full_rounded,
          label: l10n.metricBattery,
          value: '$level%',
          fraction: level / 100,
          tone: power.isBatteryLow == true
              ? DossierTone.danger
              : (power.isCharging == true
                  ? DossierTone.success
                  : DossierTone.brand),
          caption: power.isCharging == true
              ? l10n.metricCaptionChargingCapitalized
              : l10n.metricCaptionOnBatteryCapitalized,
        ),
      );
    }
    return metrics;
  }
}

/// Compliance advisories rendered as a lean, marker-led list.
class _IssueList extends StatelessWidget {
  const _IssueList({required this.details});
  final List<NonComplianceDetail> details;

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
                    size: 17,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        details[i].settingName ?? context.l10n.specSetting,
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

String _bytes(int bytes) {
  const gb = 1024 * 1024 * 1024;
  const mb = 1024 * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(0)} MB';
  return '${(bytes / 1024).toStringAsFixed(0)} KB';
}
