import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/widgets/dossier.dart';
import '../../device/services/uemb_api_client.dart';
import '../models/device_application.dart';
import '../state/device_applications_providers.dart';

/// Applications installed on this device — sourced live from the UEM console
/// (`GET /{platform}/devices/{deviceId}/applications`). No local catalog / mock
/// data.
class AppCatalogScreen extends ConsumerWidget {
  const AppCatalogScreen({super.key, this.onOpenApp});

  /// Retained for router compatibility; device applications have no standalone
  /// detail page here, so rows are informational.
  final ValueChanged<String>? onOpenApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appsAsync = ref.watch(deviceApplicationsProvider);

    return AppScaffold(
      appBar: const AppAppBar(title: 'Apps'),
      body: appsAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: DeviceIdentityException.titleFor(e, 'Could not load apps'),
          message: e.toString(),
          onRetry: () => ref.invalidate(deviceApplicationsProvider),
        ),
        data: (apps) {
          if (apps.isEmpty) {
            return const AppEmptyState(
              title: 'No applications',
              message: 'Applications installed on this device will appear here.',
              icon: Icons.apps_outlined,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(deviceApplicationsProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                Reveal(
                  child: DossierMasthead(
                    eyebrow: 'Installed apps',
                    title: '${apps.length} application'
                        '${apps.length == 1 ? '' : 's'}',
                    subtitle: 'Reported by this device',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Reveal(
                  delay: const Duration(milliseconds: 55),
                  child: DossierGroup(
                    dividerIndent: AppSpacing.md + 40 + AppSpacing.sm,
                    children: [for (final a in apps) _AppRow(app: a)],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({required this.app});
  final DeviceApplication app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, tone) = _stateTag(app);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary.withValues(alpha: 0.1),
              borderRadius: AppRadii.mediumAll,
            ),
            child: const Icon(
              Icons.android_rounded,
              color: AppColors.brandPrimary,
              size: 21,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (app.versionName != null) 'v${app.versionName}',
                    if (app.packageName != null) app.packageName!,
                  ].join('  ·  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          DossierTag(label: label, tone: tone),
        ],
      ),
    );
  }

  (String, DossierTone) _stateTag(DeviceApplication app) {
    switch (app.state) {
      case 'INSTALLED':
        return ('Installed', DossierTone.success);
      case 'REMOVED':
      case 'UNINSTALLED':
        return ('Removed', DossierTone.danger);
      case null:
        return ('Unknown', DossierTone.neutral);
      default:
        return (prettyToken(app.state!), DossierTone.neutral);
    }
  }
}
