import 'package:cdot_l10n/cdot_l10n.dart';

import '../device/services/location_spoof_detector.dart';
import 'widgets/dossier.dart';

/// Turns a [SpoofReport] into the words and colours the user sees.
///
/// Kept out of the screens so the Location screen and the Home briefing say the
/// same thing about the same evidence — in the reader's language, never the
/// detector's enum names.
abstract final class SpoofPresentation {
  /// One line per signal that fired, worst first. Developer options are
  /// deliberately last: on their own they are context, not an accusation.
  static List<String> reasons(AppLocalizations l10n, SpoofReport report) {
    final lines = <String>[];

    for (final signal in _ordered) {
      if (!report.signals.contains(signal)) continue;
      final line = _describe(l10n, report, signal);
      if (line != null) lines.add(line);
    }
    return lines;
  }

  static const List<SpoofSignal> _ordered = [
    SpoofSignal.mockProviderFlag,
    SpoofSignal.mockLocationAppActive,
    SpoofSignal.impossibleDisplacement,
    SpoofSignal.legacyMockSetting,
    SpoofSignal.knownSpooferInstalled,
    SpoofSignal.mockPermissionHolder,
    SpoofSignal.sensorAnomaly,
    SpoofSignal.developerOptions,
  ];

  static String? _describe(
    AppLocalizations l10n,
    SpoofReport report,
    SpoofSignal signal,
  ) {
    switch (signal) {
      case SpoofSignal.mockProviderFlag:
        return l10n.locationSpoofSignalMockFlag;
      case SpoofSignal.mockLocationAppActive:
        return l10n.locationSpoofSignalMockApp;
      case SpoofSignal.legacyMockSetting:
        return l10n.locationSpoofSignalLegacySetting;
      case SpoofSignal.knownSpooferInstalled:
        return l10n.locationSpoofSignalKnownApp(report.spoofAppsFound.length);
      case SpoofSignal.mockPermissionHolder:
        return l10n.locationSpoofSignalMockPermission;
      case SpoofSignal.sensorAnomaly:
        return l10n.locationSpoofSignalAnomaly;
      case SpoofSignal.impossibleDisplacement:
        final mps = report.impossibleSpeedMps;
        // The speed is the whole point of this line; without it, say nothing.
        if (mps == null) return null;
        return l10n.locationSpoofSignalJump(
          (mps * 3.6).round().toString(),
        );
      case SpoofSignal.developerOptions:
        return l10n.locationSpoofSignalDeveloperOptions;
    }
  }

  /// Colour weight for a confidence level. `low` is not shown to users at all —
  /// developer options being on is not something to alarm anyone about — so it
  /// shares the neutral tone rather than earning its own.
  static DossierTone tone(SpoofConfidence confidence) {
    switch (confidence) {
      case SpoofConfidence.high:
        return DossierTone.danger;
      case SpoofConfidence.medium:
        return DossierTone.warning;
      case SpoofConfidence.low:
      case SpoofConfidence.none:
        return DossierTone.neutral;
    }
  }

  /// Whether this report is worth telling the user about at all.
  static bool isUserVisible(SpoofReport? report) =>
      report != null &&
      (report.confidence == SpoofConfidence.medium ||
          report.confidence == SpoofConfidence.high);
}
