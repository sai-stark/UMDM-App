import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class LauncherBottomBar extends StatelessWidget {
  const LauncherBottomBar({
    super.key,
    this.onSupport,
    this.onDeviceInfo,
    this.onEnterKiosk,
    this.onExit,
    this.isKioskActive = false,
  });

  final VoidCallback? onSupport;
  final VoidCallback? onDeviceInfo;
  final VoidCallback? onEnterKiosk;
  final VoidCallback? onExit;
  final bool isKioskActive;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.8),
        border: Border(top: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Row(
        children: [
          if (onSupport != null)
            _BottomAction(
              icon: Icons.support_agent_outlined,
              label: 'Support',
              onTap: onSupport!,
            ),
          const SizedBox(width: AppSpacing.md),
          if (onDeviceInfo != null)
            _BottomAction(
              icon: Icons.info_outline,
              label: 'Device info',
              onTap: onDeviceInfo!,
            ),
          const Spacer(),
          if (isKioskActive)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: AppStatusChip(
                label: 'Kiosk on',
                tone: AppStatusTone.success,
                icon: Icons.lock,
              ),
            )
          else if (onEnterKiosk != null)
            _BottomAction(
              icon: Icons.lock_open_outlined,
              label: 'Enter kiosk',
              onTap: onEnterKiosk!,
            ),
          const SizedBox(width: AppSpacing.sm),
          if (onExit != null)
            _BottomAction(
              icon: Icons.lock_outline,
              label: 'Admin exit',
              onTap: onExit!,
            ),
        ],
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.mediumAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.mediumAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(label, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
