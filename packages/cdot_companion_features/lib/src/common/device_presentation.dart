import 'package:flutter/material.dart';

import '../device/models/device_summary.dart';
import 'widgets/dossier.dart';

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

Posture summaryPosture(DeviceSummary s) {
  final int issues = s.nonCompliance.length;
  final bool compliant = s.policyCompliant ?? true;

  if (compliant && issues == 0) {
    return Posture(
      DossierTone.success,
      Icons.verified_user_rounded,
      'Secure & compliant',
      s.securityPosture != null
          ? 'Meets policy · ${prettyToken(s.securityPosture!)} posture'
          : 'Meets every policy requirement',
    );
  }
  if (compliant) {
    return Posture(
      DossierTone.info,
      Icons.info_rounded,
      'Compliant · $issues advisor${issues == 1 ? 'y' : 'ies'}',
      'Minor policy notes — no action needed',
    );
  }
  return Posture(
    DossierTone.danger,
    Icons.gpp_maybe_rounded,
    'Not compliant',
    '$issues issue${issues == 1 ? '' : 's'} need attention',
  );
}

/// RAM / Storage / Battery readouts, built only from the fields the backend
/// actually returned (omitted otherwise — never faked).
List<DossierMetric> summaryMetrics(DeviceSummary s) {
  final metrics = <DossierMetric>[];
  final memory = s.memory;
  final power = s.power;

  if (memory?.ramUsedPercent != null) {
    final pct = memory!.ramUsedPercent!;
    metrics.add(
      DossierMetric(
        icon: Icons.memory_rounded,
        label: 'RAM',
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
        icon: Icons.storage_rounded,
        label: 'Storage',
        value: '${(storage * 100).round()}%',
        fraction: storage,
        tone: storage > 0.85 ? DossierTone.danger : DossierTone.brand,
        caption: 'used',
      ),
    );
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
        caption: power.isCharging == true ? 'charging' : 'on battery',
      ),
    );
  }
  return metrics;
}

/// Friendly device title from the model info, e.g. "Google Pixel 7".
String deviceTitle(DeviceSummary s) {
  final parts = [
    prettyToken(s.model?.manufacturer ?? ''),
    s.model?.modelName ?? '',
  ].where((e) => e.isNotEmpty).join(' ').trim();
  return parts.isEmpty ? 'Managed device' : parts;
}

String formatBytes(int bytes) {
  const gb = 1024 * 1024 * 1024;
  const mb = 1024 * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes >= mb) return '${(bytes / mb).toStringAsFixed(0)} MB';
  return '${(bytes / 1024).toStringAsFixed(0)} KB';
}
