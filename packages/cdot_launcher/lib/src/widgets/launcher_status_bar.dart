import 'dart:async';

import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Custom status bar shown at the top of the launcher. Displays the org name,
/// device label, time, and a placeholder row for wifi/battery indicators.
///
/// The indicators are static in the UI scaffold phase — they'll be fed by
/// platform channels in the real launcher.
class LauncherStatusBar extends StatefulWidget {
  const LauncherStatusBar({
    required this.organizationName,
    required this.deviceLabel,
    super.key,
  });

  final String organizationName;
  final String deviceLabel;

  @override
  State<LauncherStatusBar> createState() => _LauncherStatusBarState();
}

class _LauncherStatusBarState extends State<LauncherStatusBar> {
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
                Icons.wifi,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
                semanticLabel: 'Wi-Fi connected',
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.battery_5_bar,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
                semanticLabel: 'Battery',
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(time, style: theme.textTheme.titleMedium),
            ],
          ),
        ],
      ),
    );
  }
}
