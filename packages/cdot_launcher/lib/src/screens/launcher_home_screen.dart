import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../state/launcher_providers.dart';
import '../state/logger_provider.dart';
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
    // Eagerly initialize talker so it starts capturing logs immediately
    ref.watch(talkerProvider);

    final state = ref.watch(launcherStateProvider);
    // Swallow the system Back gesture — there's nowhere for the launcher to
    // pop to. This does NOT stop the Home or Recent-apps buttons; suppressing
    // those requires lock-task mode (see README § Android launcher behavior).
    return PopScope(
      canPop: false,
      child: AppScaffold(
        floatingActionButton: kDebugMode
            ? FloatingActionButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => TalkerScreen(
                        talker: ref.read(talkerProvider),
                      ),
                    ),
                  );
                },
                child: const Icon(Icons.bug_report),
              )
            : null,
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
                  onEnterKiosk: () => _confirmEnterKiosk(context, ref),
                  onExit: onExit,
                  isKioskActive: s.isKiosk,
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
      ),
    );
  }

  Future<void> _confirmEnterKiosk(BuildContext context, WidgetRef ref) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Enter kiosk mode?'),
        content: const Text(
          'The device will be pinned to this launcher. On most phones Android '
          'will show a one-time confirmation. To leave, use Admin exit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Enter kiosk'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final bool ok = await ref.read(launcherControllerProvider).enterKiosk();
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not enter kiosk mode. On this device, enable '
            'Settings → Security → App pinning and try again.',
          ),
        ),
      );
    }
  }
}
