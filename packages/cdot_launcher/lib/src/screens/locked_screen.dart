import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Shown outside allowed hours or when policy locks the device. Calm,
/// non-alarming visual: clock and unlock time, support contact at bottom.
class LockedScreen extends StatelessWidget {
  const LockedScreen({
    super.key,
    required this.unlocksAt,
    this.supportContact,
    this.organizationName,
  });

  final DateTime? unlocksAt;
  final String? supportContact;
  final String? organizationName;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    final String unlockLabel = unlocksAt == null
        ? l10n.launcherUnlocksWhenPolicyAllows
        : l10n.launcherUnlocksAt(
            DateFormat.Hm(l10n.localeName).format(unlocksAt!),
          );

    return AppScaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.schedule_outlined,
                  size: 56,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  organizationName == null
                      ? l10n.launcherDeviceLocked
                      : l10n.launcherDeviceLockedWithOrg(organizationName!),
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  unlockLabel,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (supportContact != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  AppCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.support_agent_outlined,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.launcherNeedHelp,
                                style: theme.textTheme.labelMedium,
                              ),
                              Text(
                                supportContact!,
                                style: theme.textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
