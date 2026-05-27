import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/catalog_providers.dart';
import '../widgets/app_catalog_tile.dart';

class AppCatalogScreen extends ConsumerWidget {
  const AppCatalogScreen({
    super.key,
    required this.onOpenApp,
  });

  final ValueChanged<String> onOpenApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(catalogControllerProvider);
    final controller = ref.read(catalogControllerProvider.notifier);
    final ThemeData theme = Theme.of(context);

    return AppScaffold(
      appBar: const AppAppBar(title: 'App Catalog'),
      body: state.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: 'Could not load apps',
          message: e.toString(),
          onRetry: controller.load,
        ),
        data: (s) => Column(
          children: [
            // ── Search bar ─────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: AppTextField(
                label: 'Search',
                hintText: 'Search apps…',
                prefixIcon: Icons.search_rounded,
                enableClearButton: true,
                onChanged: controller.setQuery,
              ),
            ),

            // ── Filter chips ───────────────────────────────────────────
            _FilterBar(
              current: s.filter,
              onChanged: controller.setFilter,
            ),

            const SizedBox(height: AppSpacing.xs),

            // ── Stats banner ────────────────────────────────────────────
            if (s.visible.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Text(
                      '${s.visible.length} app${s.visible.length == 1 ? '' : 's'}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: AppSpacing.xs),

            // ── List ────────────────────────────────────────────────────
            Expanded(
              child: s.visible.isEmpty
                  ? const AppEmptyState(
                      title: 'No apps match',
                      message: 'Try a different filter or search term.',
                      icon: Icons.search_off_rounded,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      itemCount: s.visible.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (_, i) {
                        final a = s.visible[i];
                        return AppCatalogTile(
                          app: a,
                          onTap: () => onOpenApp(a.id),
                          onAction: () => controller.install(a.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.current, required this.onChanged});
  final CatalogFilter current;
  final ValueChanged<CatalogFilter> onChanged;

  static const List<(CatalogFilter, String, IconData)> _options = [
    (CatalogFilter.all, 'All', Icons.grid_view_rounded),
    (CatalogFilter.installed, 'Installed', Icons.check_circle_outline),
    (CatalogFilter.available, 'Available', Icons.download_outlined),
    (CatalogFilter.required, 'Required', Icons.push_pin_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: _options.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final (f, label, icon) = _options[i];
          final bool selected = f == current;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            child: GestureDetector(
              onTap: () => onChanged(f),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.brandPrimary
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: AppRadii.mediumAll,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: selected
                          ? Colors.white
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: selected
                            ? Colors.white
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
