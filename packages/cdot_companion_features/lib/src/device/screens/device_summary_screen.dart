import 'package:cdot_design_system/cdot_design_system.dart';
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
    final summaryAsync = ref.watch(deviceSummaryProvider);

    return AppScaffold(
      appBar: const AppAppBar(title: 'Device summary'),
      body: summaryAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: DeviceIdentityException.titleFor(e, 'Could not load device summary'),
          message: e.toString(),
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
            eyebrow: 'Device report',
            title: title.isEmpty ? 'Device' : title,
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
          reveal(MetricStrip(metrics: _metrics(summary))),
        ],

        // ── 01 Identity ─────────────────────────────────────────────────
        section(
          'Identity',
          SpecList(
            items: [
              Spec('Serial', summary.serialNo ?? '—', mono: true),
              Spec('Device ID', summary.id, mono: true),
              if (model?.productName != null)
                Spec('Product', model!.productName!),
              if (model?.deviceType != null)
                Spec('Form factor', prettyToken(model!.deviceType!)),
            ],
          ),
        ),

        // ── 02 Enrollment ───────────────────────────────────────────────
        section(
          'Enrollment',
          SpecList(
            items: [
              if (summary.enrollmentTime != null)
                Spec(
                  'Enrolled',
                  DateFormat.yMMMMd().add_jm().format(summary.enrollmentTime!),
                ),
              if (summary.ownership != null)
                Spec('Ownership', prettyToken(summary.ownership!)),
              if (summary.managementMode != null)
                Spec('Management', prettyToken(summary.managementMode!)),
              if (summary.policyShortName != null)
                Spec('Policy', summary.policyShortName!),
            ],
          ),
        ),

        // ── 03 Software ─────────────────────────────────────────────────
        if (software != null)
          section(
            'Software',
            SpecList(
              items: [
                if (software.androidBuildNumber != null)
                  Spec('Build', software.androidBuildNumber!, mono: true),
                if (software.securityPatchLevel != null)
                  Spec('Security patch', software.securityPatchLevel!),
                if (software.systemUpdateStatus != null)
                  Spec(
                    'System update',
                    prettyToken(software.systemUpdateStatus!),
                  ),
                if (software.androidDevicePolicyVersionName != null)
                  Spec('Policy app', software.androidDevicePolicyVersionName!),
                if (software.bootloaderVersion != null)
                  Spec('Bootloader', software.bootloaderVersion!, mono: true),
                if (software.deviceKernelVersion != null)
                  Spec('Kernel', software.deviceKernelVersion!, mono: true),
                if (software.primaryLanguageCode != null)
                  Spec('Language', software.primaryLanguageCode!),
              ],
            ),
          ),

        // ── 04 Network ──────────────────────────────────────────────────
        if (network != null)
          section(
            'Network',
            SpecList(
              items: [
                if (network.networkOperatorName != null)
                  Spec('Operator', network.networkOperatorName!),
                if (network.imei != null)
                  Spec('IMEI', network.imei!, mono: true),
                if (network.wifiMacAddress != null)
                  Spec('Wi-Fi MAC', network.wifiMacAddress!, mono: true),
              ],
            ),
          ),

        // ── SIM(s) ──────────────────────────────────────────────────────
        for (final sim in network?.sims ?? const <DeviceSimInfo>[])
          section(
            'SIM · ${(sim.carrierName ?? 'Unknown').toUpperCase()}',
            SpecList(
              items: [
                if (sim.activationState != null)
                  Spec('Activation', prettyToken(sim.activationState!)),
                if (sim.configMode != null)
                  Spec('Config', prettyToken(sim.configMode!)),
                if (sim.iccId != null) Spec('ICCID', sim.iccId!, mono: true),
              ],
            ),
          ),

        // ── Display ─────────────────────────────────────────────────────
        for (final display in summary.displays)
          section(
            'Display',
            SpecList(
              items: [
                Spec(
                  'Resolution',
                  '${display.width ?? '?'} × ${display.height ?? '?'}',
                ),
                if (display.refreshRate != null)
                  Spec('Refresh rate', '${display.refreshRate} Hz'),
                if (display.density != null)
                  Spec('Density', '${display.density} dpi'),
                if (display.state != null)
                  Spec('State', prettyToken(display.state!)),
              ],
            ),
          ),

        // ── Compliance advisories ───────────────────────────────────────
        if (summary.nonCompliance.isNotEmpty)
          section(
            'Compliance notes',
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
        title: 'Secure & compliant',
        detail: s.securityPosture != null
            ? 'Meets policy · ${prettyToken(s.securityPosture!)} posture'
            : 'Meets every policy requirement',
        trailing: tag,
      );
    }
    if (compliant) {
      return PostureBanner(
        tone: DossierTone.info,
        icon: Icons.info_rounded,
        title: 'Compliant · $issues advisor${issues == 1 ? 'y' : 'ies'}',
        detail: 'Minor policy notes below — no action needed',
        trailing: tag,
      );
    }
    return PostureBanner(
      tone: DossierTone.danger,
      icon: Icons.gpp_maybe_rounded,
      title: 'Not compliant',
      detail: '$issues issue${issues == 1 ? '' : 's'} need attention',
      trailing: tag,
    );
  }

  List<DossierMetric> _metrics(DeviceSummary s) {
    final metrics = <DossierMetric>[];
    final memory = s.memory;
    final power = s.power;

    if (memory != null) {
      if (memory.ramUsedPercent != null) {
        metrics.add(
          DossierMetric(
            icon: Icons.memory_rounded,
            label: 'RAM',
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
            label: 'Storage',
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
          label: 'Battery',
          value: '$level%',
          fraction: level / 100,
          tone: power.isBatteryLow == true
              ? DossierTone.danger
              : (power.isCharging == true
                  ? DossierTone.success
                  : DossierTone.brand),
          caption: power.isCharging == true ? 'Charging' : 'On battery',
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
                        details[i].settingName ?? 'Setting',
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
