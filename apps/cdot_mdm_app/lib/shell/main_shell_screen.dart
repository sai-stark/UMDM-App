import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Main tabbed shell. The inner navigator preserves per-tab state via the
/// [StatefulNavigationShell] instance from `go_router`.
class MainShellScreen extends StatelessWidget {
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
      route: '/support',
      label: 'Support',
      iconOutlined: Icons.support_agent_outlined,
      iconFilled: Icons.support_agent,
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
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
