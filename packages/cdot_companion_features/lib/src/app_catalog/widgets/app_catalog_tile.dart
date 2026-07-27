import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

class AppCatalogTile extends StatelessWidget {
  const AppCatalogTile({
    required this.app,
    required this.onTap,
    required this.onAction,
    super.key,
  });

  final ManagedApp app;
  final VoidCallback onTap;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      semanticLabel: '${app.name}, ${statusLabel(context.l10n, app.state)}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AppIconPlaceholder(name: app.name),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(app.name, style: theme.textTheme.titleMedium),
                if (app.shortDescription != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    app.shortDescription!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                _StatusChipFor(state: app.state),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _ActionButton(state: app.state, onTap: onAction),
        ],
      ),
    );
  }

  /// Localized label for a managed-app state — shared by the semantic label and
  /// the status chip so the two can never disagree.
  static String statusLabel(AppLocalizations l10n, ManagedAppState s) {
    switch (s) {
      case ManagedAppState.installed:
        return l10n.appStateInstalled;
      case ManagedAppState.installing:
        return l10n.appStateInstalling;
      case ManagedAppState.available:
        return l10n.appStateAvailable;
      case ManagedAppState.updateAvailable:
        return l10n.appStateUpdateAvailable;
      case ManagedAppState.required:
        return l10n.appStateRequired;
      case ManagedAppState.blocked:
        return l10n.appStateBlocked;
      case ManagedAppState.failed:
        return l10n.appStateInstallFailed;
    }
  }
}

class _StatusChipFor extends StatelessWidget {
  const _StatusChipFor({required this.state});
  final ManagedAppState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state) {
      case ManagedAppState.installed:
        return AppStatusChip(
          label: l10n.appStateInstalled,
          tone: AppStatusTone.success,
          icon: Icons.check_circle,
          compact: true,
        );
      case ManagedAppState.installing:
        return AppStatusChip(
          label: l10n.appStateInstalling,
          tone: AppStatusTone.info,
          icon: Icons.download,
          compact: true,
        );
      case ManagedAppState.available:
        return AppStatusChip(
          label: l10n.appStateAvailable,
          tone: AppStatusTone.neutral,
          icon: Icons.inventory_2_outlined,
          compact: true,
        );
      case ManagedAppState.updateAvailable:
        return AppStatusChip(
          label: l10n.appStateUpdateAvailable,
          tone: AppStatusTone.warning,
          icon: Icons.system_update_alt,
          compact: true,
        );
      case ManagedAppState.required:
        return AppStatusChip(
          label: l10n.appStateRequired,
          tone: AppStatusTone.warning,
          icon: Icons.push_pin_outlined,
          compact: true,
        );
      case ManagedAppState.blocked:
        return AppStatusChip(
          label: l10n.appStateBlocked,
          tone: AppStatusTone.danger,
          icon: Icons.block,
          compact: true,
        );
      case ManagedAppState.failed:
        return AppStatusChip(
          label: l10n.appStateFailed,
          tone: AppStatusTone.danger,
          icon: Icons.error_outline,
          compact: true,
        );
    }
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.state, required this.onTap});
  final ManagedAppState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state) {
      case ManagedAppState.installed:
        return AppButton(
          label: l10n.actionOpen,
          onPressed: onTap,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.small,
        );
      case ManagedAppState.installing:
        return AppButton(
          label: l10n.appStateInstalling,
          loading: true,
          onPressed: null,
          size: AppButtonSize.small,
        );
      case ManagedAppState.updateAvailable:
        return AppButton(
          label: l10n.actionUpdate,
          onPressed: onTap,
          size: AppButtonSize.small,
        );
      case ManagedAppState.available:
      case ManagedAppState.required:
        return AppButton(
          label: l10n.actionInstall,
          onPressed: onTap,
          size: AppButtonSize.small,
        );
      case ManagedAppState.blocked:
        return AppButton(
          label: l10n.appStateBlocked,
          onPressed: null,
          variant: AppButtonVariant.tertiary,
          size: AppButtonSize.small,
        );
      case ManagedAppState.failed:
        return AppButton(
          label: l10n.actionRetry,
          onPressed: onTap,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.small,
        );
    }
  }
}

class _AppIconPlaceholder extends StatelessWidget {
  const _AppIconPlaceholder({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    // Elegant, muted visual palettes (grounded, executive feel, zero high-contrast neon slop)
    final List<Color> colors = switch (name.toLowerCase()) {
      final s when s.contains('time') => [const Color(0xFF6366F1), const Color(0xFF4F46E5)], // Slate Indigo
      final s when s.contains('safe') => [const Color(0xFF10B981), const Color(0xFF059669)], // Soft Emerald Green
      final s when s.contains('fleet') => [const Color(0xFFF59E0B), const Color(0xFFD97706)], // Soft Muted Amber
      _ => [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)], // Refined Azure Blue
    };

    final IconData icon = switch (name.toLowerCase()) {
      final s when s.contains('time') => Icons.today_outlined,
      final s when s.contains('safe') => Icons.shield_outlined,
      final s when s.contains('fleet') => Icons.local_shipping_outlined,
      _ => Icons.widgets_outlined,
    };

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadii.mediumAll,
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        color: Colors.white,
        size: 22,
      ),
    );
  }
}
