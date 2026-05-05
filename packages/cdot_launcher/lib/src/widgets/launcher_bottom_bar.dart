import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class LauncherBottomBar extends StatelessWidget {
  const LauncherBottomBar({
    super.key,
    this.onSupport,
    this.onDeviceInfo,
    this.onEnterKiosk,
    this.onExit,
    this.onDebug,
    this.isKioskActive = false,
  });

  final VoidCallback? onSupport;
  final VoidCallback? onDeviceInfo;
  final VoidCallback? onEnterKiosk;
  final VoidCallback? onExit;
  final VoidCallback? onDebug;
  final bool isKioskActive;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.85),
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // ── Left group: utility actions ──
            if (onDebug != null)
              _BottomIconAction(
                icon: Icons.bug_report_outlined,
                tooltip: 'Debug logs',
                onTap: onDebug!,
              ),
            if (onDebug != null && onSupport != null)
              const SizedBox(width: AppSpacing.xs),
            if (onSupport != null)
              _BottomAction(
                icon: Icons.support_agent_outlined,
                label: 'Support',
                onTap: onSupport!,
              ),
            if (onSupport != null && onDeviceInfo != null)
              const SizedBox(width: AppSpacing.xs),
            if (onDeviceInfo != null)
              _BottomAction(
                icon: Icons.info_outline_rounded,
                label: 'Device info',
                onTap: onDeviceInfo!,
              ),

            const Spacer(),

            // ── Right group: kiosk controls ──
            if (isKioskActive)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: AppStatusChip(
                  label: 'Kiosk active',
                  tone: AppStatusTone.success,
                  icon: Icons.lock_rounded,
                ),
              )
            else if (onEnterKiosk != null)
              _KioskButton(onTap: onEnterKiosk!),
            if (onEnterKiosk != null && onExit != null)
              const SizedBox(width: AppSpacing.sm),
            if (onExit != null)
              _BottomAction(
                icon: Icons.admin_panel_settings_outlined,
                label: 'Admin exit',
                onTap: onExit!,
              ),
          ],
        ),
      ),
    );
  }
}

/// Themed "Enter kiosk" button using a filled tonal style so it stands out
/// without clashing with the overall design language.
class _KioskButton extends StatelessWidget {
  const _KioskButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonal(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mediumAll,
        ),
        textStyle: Theme.of(context).textTheme.labelLarge,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_open_rounded, size: 18),
          SizedBox(width: AppSpacing.xs),
          Text('Enter kiosk'),
        ],
      ),
    );
  }
}

/// Standard text+icon bottom-bar action.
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
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon-only bottom-bar action for compact items (e.g. debug).
class _BottomIconAction extends StatelessWidget {
  const _BottomIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.mediumAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.mediumAll,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Icon(
              icon,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    );
  }
}
