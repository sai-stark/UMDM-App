import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';

import 'app_tile.dart';

/// Responsive grid of app tiles. Column count adapts to breakpoints:
/// phone portrait 4 / phone landscape 6 / tablet portrait 6 / tablet
/// landscape 8.
class AppGrid extends StatelessWidget {
  const AppGrid({
    required this.apps,
    required this.onLaunch,
    super.key,
  });

  final List<ManagedApp> apps;
  final ValueChanged<ManagedApp> onLaunch;

  int _columns(BoxConstraints c) {
    if (c.maxWidth >= 1200) return 8;
    if (c.maxWidth >= 900) return 6;
    if (c.maxWidth >= 600) return 6;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    if (apps.isEmpty) {
      return AppEmptyState(
        title: context.l10n.launcherNoAppsTitle,
        message: context.l10n.launcherNoAppsBody,
        icon: Icons.apps_outlined,
      );
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final int cols = _columns(constraints);
        return GridView.builder(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: AppSpacing.lg,
            crossAxisSpacing: AppSpacing.md,
            mainAxisExtent: 112,
          ),
          itemCount: apps.length,
          itemBuilder: (_, i) {
            final ManagedApp app = apps[i];
            return AppTile(app: app, onTap: () => onLaunch(app));
          },
        );
      },
    );
  }
}
