import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/widgets/dossier.dart';
import '../../device/services/uemb_api_client.dart';
import '../../profile/models/android_profile.dart';
import '../../profile/state/profile_providers.dart';

/// Work apps managed for this device — sourced from the live management
/// profile's application policies. No local catalog / mock data.
class AppCatalogScreen extends ConsumerWidget {
  const AppCatalogScreen({super.key, this.onOpenApp});

  /// Retained for router compatibility; managed apps have no standalone detail
  /// page here, so rows are informational.
  final ValueChanged<String>? onOpenApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(deviceProfileProvider);

    return AppScaffold(
      appBar: const AppAppBar(title: 'Apps'),
      body: profileAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: DeviceIdentityException.titleFor(e, 'Could not load apps'),
          message: e.toString(),
          onRetry: () => ref.invalidate(deviceProfileProvider),
        ),
        data: (profile) {
          final apps = profile.applications;
          if (apps.isEmpty) {
            return const AppEmptyState(
              title: 'No managed apps',
              message: 'Apps assigned to this device by IT will appear here.',
              icon: Icons.apps_outlined,
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(deviceProfileProvider),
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
                    eyebrow: 'Work apps',
                    title: '${apps.length} managed app'
                        '${apps.length == 1 ? '' : 's'}',
                    subtitle: 'Assigned by your organization',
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
  final ApplicationPolicy app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, tone) = _install(app.installType);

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
                  app.applicationName ?? app.packageName ?? 'App',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (app.applicationVersion != null)
                      'v${app.applicationVersion}',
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

  (String, DossierTone) _install(String? type) {
    switch (type) {
      case 'FORCE_INSTALLED':
        return ('Required', DossierTone.info);
      case 'INSTALL_REMOVABLE':
        return ('Installed', DossierTone.success);
      case 'AVAILABLE':
        return ('Available', DossierTone.neutral);
      case 'BLOCKED':
        return ('Blocked', DossierTone.danger);
      default:
        return (prettyToken(type ?? 'Unknown'), DossierTone.neutral);
    }
  }
}
