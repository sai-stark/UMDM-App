import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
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
      semanticLabel: '${app.name}, ${_statusLabel(app.state)}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: AppRadii.mediumAll,
            ),
            alignment: Alignment.center,
            child: Text(
              app.name.characters.first.toUpperCase(),
              style: theme.textTheme.titleLarge,
            ),
          ),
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

  static String _statusLabel(ManagedAppState s) {
    switch (s) {
      case ManagedAppState.installed:
        return 'Installed';
      case ManagedAppState.installing:
        return 'Installing';
      case ManagedAppState.available:
        return 'Available';
      case ManagedAppState.updateAvailable:
        return 'Update available';
      case ManagedAppState.required:
        return 'Required';
      case ManagedAppState.blocked:
        return 'Blocked';
      case ManagedAppState.failed:
        return 'Install failed';
    }
  }
}

class _StatusChipFor extends StatelessWidget {
  const _StatusChipFor({required this.state});
  final ManagedAppState state;

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case ManagedAppState.installed:
        return const AppStatusChip(
          label: 'Installed',
          tone: AppStatusTone.success,
          icon: Icons.check_circle,
          compact: true,
        );
      case ManagedAppState.installing:
        return const AppStatusChip(
          label: 'Installing',
          tone: AppStatusTone.info,
          icon: Icons.download,
          compact: true,
        );
      case ManagedAppState.available:
        return const AppStatusChip(
          label: 'Available',
          tone: AppStatusTone.neutral,
          icon: Icons.inventory_2_outlined,
          compact: true,
        );
      case ManagedAppState.updateAvailable:
        return const AppStatusChip(
          label: 'Update available',
          tone: AppStatusTone.warning,
          icon: Icons.system_update_alt,
          compact: true,
        );
      case ManagedAppState.required:
        return const AppStatusChip(
          label: 'Required',
          tone: AppStatusTone.warning,
          icon: Icons.push_pin_outlined,
          compact: true,
        );
      case ManagedAppState.blocked:
        return const AppStatusChip(
          label: 'Blocked',
          tone: AppStatusTone.danger,
          icon: Icons.block,
          compact: true,
        );
      case ManagedAppState.failed:
        return const AppStatusChip(
          label: 'Failed',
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
    switch (state) {
      case ManagedAppState.installed:
        return AppButton(
          label: 'Open',
          onPressed: onTap,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.small,
        );
      case ManagedAppState.installing:
        return const AppButton(
          label: 'Installing',
          loading: true,
          onPressed: null,
          size: AppButtonSize.small,
        );
      case ManagedAppState.updateAvailable:
        return AppButton(
          label: 'Update',
          onPressed: onTap,
          size: AppButtonSize.small,
        );
      case ManagedAppState.available:
      case ManagedAppState.required:
        return AppButton(
          label: 'Install',
          onPressed: onTap,
          size: AppButtonSize.small,
        );
      case ManagedAppState.blocked:
        return const AppButton(
          label: 'Blocked',
          onPressed: null,
          variant: AppButtonVariant.tertiary,
          size: AppButtonSize.small,
        );
      case ManagedAppState.failed:
        return AppButton(
          label: 'Retry',
          onPressed: onTap,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.small,
        );
    }
  }
}
