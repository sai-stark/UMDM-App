import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/launcher_providers.dart';
import '../widgets/app_grid.dart';
import '../widgets/launcher_bottom_bar.dart';
import '../widgets/launcher_status_bar.dart';
import '../widgets/wallpaper_background.dart';

class LauncherHomeScreen extends ConsumerWidget {
  const LauncherHomeScreen({
    super.key,
    this.onSupport,
    this.onDeviceInfo,
    this.onExit,
  });

  final VoidCallback? onSupport;
  final VoidCallback? onDeviceInfo;
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<dynamic> state = ref.watch(launcherStateProvider);
    return AppScaffold(
      body: WallpaperBackground(
        child: state.when(
          data: (s) => Column(
            children: [
              LauncherStatusBar(
                organizationName: s.organizationName ?? 'Organization',
                deviceLabel: s.deviceLabel ?? 'Managed device',
              ),
              Expanded(
                child: AppGrid(
                  apps: s.apps,
                  onLaunch: (a) => ref
                      .read(launcherControllerProvider)
                      .launchApp(a.packageName),
                ),
              ),
              LauncherBottomBar(
                onSupport: onSupport,
                onDeviceInfo: onDeviceInfo,
                onExit: onExit,
              ),
            ],
          ),
          loading: () => const AppLoadingView(),
          error: (e, _) => AppErrorView(
            title: 'Couldn\'t load launcher',
            message: e.toString(),
            onRetry: () => ref.invalidate(launcherStateProvider),
          ),
        ),
      ),
    );
  }
}
