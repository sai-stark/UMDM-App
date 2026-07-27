import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/catalog_providers.dart';

class AppDetailScreen extends ConsumerWidget {
  const AppDetailScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final ManagedApp? app = findAppById(ref, id);
    if (app == null) {
      return AppScaffold(
        appBar: AppAppBar(title: l10n.appDetailTitle),
        body: AppEmptyState(
          title: l10n.appNotFoundTitle,
          message: l10n.appNotFoundBody,
          icon: Icons.search_off,
        ),
      );
    }
    final ThemeData theme = Theme.of(context);
    final controller = ref.read(catalogControllerProvider.notifier);

    return AppScaffold(
      appBar: AppAppBar(title: app.name),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: AppRadii.mediumAll,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        app.name.characters.first.toUpperCase(),
                        style: theme.textTheme.displayMedium,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(app.name,
                              style: theme.textTheme.headlineMedium),
                          Text(
                            app.publisher,
                            style: theme.textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (app.longDescription != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(app.longDescription!, style: theme.textTheme.bodyLarge),
                ],
                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(label: l10n.sectionDetails),
                _DetailRow(
                  label: l10n.specVersion,
                  value: app.version ?? l10n.valueNone,
                ),
                _DetailRow(
                  label: l10n.specSize,
                  value: _formatBytes(l10n, app.sizeBytes),
                ),
                _DetailRow(
                  label: l10n.specPackage,
                  value: app.packageName,
                ),
                if (app.permissions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppSectionHeader(label: l10n.sectionPermissions),
                  for (final p in app.permissions)
                    AppListTile(
                      title: p,
                      leading: Icon(
                        Icons.lock_outline,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: AppButton(
                label:
                    app.isInstalled ? l10n.actionOpen : l10n.actionInstall,
                onPressed: () => controller.install(app.id),
                expand: true,
                size: AppButtonSize.large,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatBytes(AppLocalizations l10n, int? bytes) {
    if (bytes == null) return l10n.valueNone;
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(0)} MB';
    return '${(mb / 1024).toStringAsFixed(1)} GB';
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.labelMedium),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
