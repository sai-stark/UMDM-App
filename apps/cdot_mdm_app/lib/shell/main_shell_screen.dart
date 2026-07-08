import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_launcher/cdot_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../providers/app_providers.dart';

/// Main tabbed shell. The inner navigator preserves per-tab state via the
/// [StatefulNavigationShell] instance from `go_router`.
class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _tabs = <_TabSpec>[
    _TabSpec(
      route: '/home',
      label: 'Home',
      iconOutlined: Icons.home_outlined,
      iconFilled: Icons.home,
    ),
    _TabSpec(
      route: '/apps',
      label: 'Apps',
      iconOutlined: Icons.apps_outlined,
      iconFilled: Icons.apps,
    ),
    _TabSpec(
      route: '/messages',
      label: 'Messages',
      iconOutlined: Icons.mail_outline,
      iconFilled: Icons.mail,
    ),
    _TabSpec(
      route: '/device/info',
      label: 'Device',
      iconOutlined: Icons.devices_outlined,
      iconFilled: Icons.devices,
    ),
    _TabSpec(
      route: '/settings',
      label: 'Settings',
      iconOutlined: Icons.settings_outlined,
      iconFilled: Icons.settings,
    ),
  ];

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Eagerly initialize talker so it starts capturing logs immediately
    ref.watch(talkerProvider);

    // Show the debug-logs viewer in debug builds, OR in any build once the EMM
    // pushes the `debug_mode` managed-config restriction as true.
    final emmDebugMode = ref.watch(mdmConfigProvider).value?.debugMode ?? false;
    final showDebugLogs = kDebugMode || emmDebugMode;

    return Scaffold(
      body: navigationShell,
      floatingActionButton: showDebugLogs
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // DeviceMode cycler stays a dev-only (debug build) affordance.
                if (kDebugMode) ...[
                  FloatingActionButton.small(
                    heroTag: 'debug-device-mode',
                    tooltip: 'Cycle DeviceMode (debug)',
                    onPressed: () {
                      final current = ref.read(kioskModeProvider);
                      final next = DeviceMode.values[
                          (current.index + 1) % DeviceMode.values.length];
                      ref.read(kioskModeProvider.notifier).state = next;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('DeviceMode → ${next.name}'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                      context.go(
                        next == DeviceMode.agent ? '/home' : '/launcher',
                      );
                    },
                    child: const Icon(Icons.swap_horiz),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                FloatingActionButton(
                  heroTag: 'debug-talker',
                  tooltip: 'Debug logs',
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
                ),
              ],
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onTap,
        destinations: [
          for (final t in _tabs)
            NavigationDestination(
              icon: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Icon(t.iconOutlined),
              ),
              selectedIcon: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Icon(t.iconFilled),
              ),
              label: t.label,
            ),
        ],
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({
    required this.route,
    required this.label,
    required this.iconOutlined,
    required this.iconFilled,
  });
  final String route;
  final String label;
  final IconData iconOutlined;
  final IconData iconFilled;
}
