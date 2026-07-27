import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../state/launcher_providers.dart';

/// Custom status bar shown at the top of the launcher. Displays the org name,
/// device label, time, Wi-Fi indicator, and battery level.
///
/// Wi-Fi / battery are pulled from [launcherStateProvider]; on platforms
/// where the controller can't read them (mock, web, desktop) the fields are
/// null and the icons render in a neutral fallback state.
class LauncherStatusBar extends ConsumerStatefulWidget {
  const LauncherStatusBar({
    required this.organizationName,
    required this.deviceLabel,
    super.key,
  });

  final String organizationName;
  final String deviceLabel;

  @override
  ConsumerState<LauncherStatusBar> createState() => _LauncherStatusBarState();
}

class _LauncherStatusBarState extends ConsumerState<LauncherStatusBar> {
  late Timer _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String time = DateFormat.Hm().format(_now);
    final state = ref.watch(launcherStateProvider).valueOrNull;
    final bool? wifi = state?.wifiConnected;
    final int? battery = state?.batteryPercent;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.8),
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outline),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary,
              borderRadius: AppRadii.smallAll,
            ),
            alignment: Alignment.center,
            child: const Text(
              'C',
              style: TextStyle(
                color: AppColors.brandOnPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.organizationName,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                widget.deviceLabel,
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Icon(
                _wifiIcon(wifi),
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
                semanticLabel: _wifiLabel(context.l10n, wifi),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (battery != null) ...[
                Text(
                  '$battery%',
                  style: theme.textTheme.labelMedium,
                  semanticsLabel: context.l10n.launcherBatteryPercent(battery),
                ),
                const SizedBox(width: AppSpacing.xxs),
              ],
              Icon(
                _batteryIcon(battery),
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
                semanticLabel: battery == null
                    ? context.l10n.launcherBatteryUnknown
                    : context.l10n.launcherBatteryPercent(battery),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(time, style: theme.textTheme.titleMedium),
            ],
          ),
        ],
      ),
    );
  }

  IconData _wifiIcon(bool? wifi) {
    if (wifi == null) return Icons.wifi;
    return wifi ? Icons.wifi : Icons.wifi_off;
  }

  String _wifiLabel(AppLocalizations l10n, bool? wifi) {
    if (wifi == null) return l10n.launcherWifiUnknown;
    return wifi ? l10n.launcherWifiConnected : l10n.launcherWifiDisconnected;
  }

  IconData _batteryIcon(int? pct) {
    if (pct == null) return Icons.battery_unknown;
    if (pct >= 90) return Icons.battery_full;
    if (pct >= 70) return Icons.battery_5_bar;
    if (pct >= 50) return Icons.battery_4_bar;
    if (pct >= 30) return Icons.battery_3_bar;
    if (pct >= 15) return Icons.battery_2_bar;
    return Icons.battery_alert;
  }
}
