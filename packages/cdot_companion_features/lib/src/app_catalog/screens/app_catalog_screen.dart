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
    return AppScaffold(
      appBar: const AppAppBar(title: 'Apps'),
      body: state.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: 'Could not load apps',
          message: e.toString(),
          onRetry: controller.load,
        ),
        data: (s) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: AppTextField(
                label: 'Search',
                hintText: 'Search apps',
                prefixIcon: Icons.search,
                enableClearButton: true,
                onChanged: controller.setQuery,
              ),
            ),
            _FilterBar(
              current: s.filter,
              onChanged: controller.setFilter,
            ),
            Expanded(
              child: s.visible.isEmpty
                  ? const AppEmptyState(
                      title: 'No apps match',
                      message: 'Try a different filter or search term.',
                      icon: Icons.search_off,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      itemCount: s.visible.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.sm),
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

  static const List<(CatalogFilter, String)> _options = [
    (CatalogFilter.all, 'All'),
    (CatalogFilter.installed, 'Installed'),
    (CatalogFilter.available, 'Available'),
    (CatalogFilter.required, 'Required'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: _options.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final (f, label) = _options[i];
          final bool selected = f == current;
          return ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => onChanged(f),
          );
        },
      ),
    );
  }
}
