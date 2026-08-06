import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

import '../device/models/device_summary.dart';
import 'widgets/dossier.dart';
import 'package:cdot_design_system/cdot_design_system.dart';

/// Maps the real [DeviceSummary] (from the UEM API) into the shared dossier
/// presentation types, so Home, the Device hub and the reports all derive
/// posture and instrument readings from one place — never from mock data.

class Posture {
  const Posture(this.tone, this.icon, this.title, this.detail);
  final DossierTone tone;
  final IconData icon;
  final String title;
  final String detail;
}

Posture summaryPosture(AppLocalizations l10n, DeviceSummary s) {
  final int issues = s.nonCompliance.length;
  final bool compliant = s.policyCompliant ?? true;

  if (compliant && issues == 0) {
    return Posture(
      DossierTone.success,
      AppIcons.verifiedUser,
      l10n.postureSecureCompliant,
      s.securityPosture != null
          ? l10n.postureMeetsPolicyWith(prettyToken(s.securityPosture!))
          : l10n.postureMeetsEveryRequirement,
    );
  }
  if (compliant) {
    return Posture(
      DossierTone.info,
      AppIcons.info,
      l10n.postureCompliantAdvisories(issues),
      l10n.postureMinorNotes,
    );
  }
  return Posture(
    DossierTone.danger,
    AppIcons.protectionWarning,
    l10n.postureNotCompliant,
    l10n.postureIssuesNeedAttention(issues),
  );
}

/// RAM / Storage / Battery readouts, built only from the fields the backend
/// actually returned (omitted otherwise — never faked).
List<DossierMetric> summaryMetrics(AppLocalizations l10n, DeviceSummary s) {
  final metrics = <DossierMetric>[];
  final memory = s.memory;
  final power = s.power;

  if (memory?.ramUsedPercent != null) {
    final pct = memory!.ramUsedPercent!;
    metrics.add(
      DossierMetric(
        icon: AppIcons.processor,
        label: l10n.metricRam,
        value: '$pct%',
        fraction: pct / 100,
        tone: pct > 85 ? DossierTone.danger : DossierTone.brand,
        caption: memory.ramUsed != null && memory.totalRam != null
            ? '${formatBytes(memory.ramUsed!)} / ${formatBytes(memory.totalRam!)}'
            : null,
      ),
    );
  }

  final storage = memory?.storageUsedFraction;
  if (storage != null) {
    metrics.add(
      DossierMetric(
        icon: AppIcons.storage,
        label: l10n.metricStorage,
        value: '${(storage * 100).round()}%',
        fraction: storage,
        tone: storage > 0.85 ? DossierTone.danger : DossierTone.brand,
        caption: l10n.metricCaptionUsed,
      ),
    );
  }

  if (power?.batteryLevel != null) {
    final level = power!.batteryLevel!;
    metrics.add(
      DossierMetric(
        icon: power.isCharging == true
            ? AppIcons.batteryCharging
            : AppIcons.batteryFull,
        label: l10n.metricBattery,
        value: '$level%',
        fraction: level / 100,
        tone: power.isBatteryLow == true
            ? DossierTone.danger
            : (power.isCharging == true
                ? DossierTone.success
                : DossierTone.brand),
        caption: power.isCharging == true
            ? l10n.metricCaptionCharging
            : l10n.metricCaptionOnBattery,
      ),
    );
  }
  return metrics;
}

/// Friendly device title from the model info, e.g. "Google Pixel 7".
String deviceTitle(AppLocalizations l10n, DeviceSummary s) {
  final parts = [
    prettyToken(s.model?.manufacturer ?? ''),
    s.model?.modelName ?? '',
  ].where((e) => e.isNotEmpty).join(' ').trim();
  return parts.isEmpty ? l10n.deviceFallbackName : parts;
}

/// Plain-language explanation for the device's Android Enterprise management
/// mode — "Profile Owner" / "Device Owner" are correct but meaningless to a
/// reader who isn't an IT administrator. Returns null for anything else
/// (there isn't a stable, small enum to explain for other values).
String? managementModeHint(AppLocalizations l10n, String raw) {
  final upper = raw.toUpperCase();
  if (upper.contains('PROFILE_OWNER')) {
    return l10n.specManagementProfileOwnerHint;
  }
  if (upper.contains('DEVICE_OWNER')) {
    return l10n.specManagementDeviceOwnerHint;
  }
  return null;
}

String formatBytes(int bytes) {
  const gb = 1024 * 1024 * 1024;
  const mb = 1024 * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(0)} MB';
  return '${(bytes / 1024).toStringAsFixed(0)} KB';
}
