import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:cdot_launcher/cdot_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../providers/app_providers.dart';

/// Main tabbed shell. The inner navigator preserves per-tab state via the
/// [StatefulNavigationShell] instance from `go_router`.
///
/// The bottom bar is a bespoke dossier component — a pill-highlighted,
/// thumb-reachable rail — rather than a stock [NavigationBar], so the shell
/// matches the reports' visual language.
class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  // Order MUST match the router's StatefulShellBranch order. Built per-frame
  // rather than held in a `const` list so the labels follow the active locale.
  static List<_TabSpec> _tabsFor(AppLocalizations l10n) => <_TabSpec>[
        _TabSpec(
          label: l10n.navHome,
          iconOutlined: Icons.home_outlined,
          iconFilled: Icons.home_rounded,
        ),
        _TabSpec(
          label: l10n.navApps,
          iconOutlined: Icons.grid_view_outlined,
          iconFilled: Icons.grid_view_rounded,
        ),
        _TabSpec(
          label: l10n.navInbox,
          iconOutlined: Icons.mail_outline_rounded,
          iconFilled: Icons.mail_rounded,
        ),
        _TabSpec(
          label: l10n.navDevice,
          iconOutlined: Icons.smartphone_outlined,
          iconFilled: Icons.smartphone_rounded,
        ),
        _TabSpec(
          label: l10n.navSettings,
          iconOutlined: Icons.tune_outlined,
          iconFilled: Icons.tune_rounded,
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
    // Eagerly initialize talker so it starts capturing logs immediately.
    ref.watch(talkerProvider);

    // Show the debug-logs viewer in debug builds, OR in any build once the EMM
    // pushes the `debug_mode` managed-config restriction as true.
    final emmDebugMode = ref.watch(mdmConfigProvider).value?.debugMode ?? false;
    final showDebugLogs = kDebugMode || emmDebugMode;

    return Scaffold(
      body: navigationShell,
      // Docked to the top-right rather than floating over the bottom of the
      // scrollable content every screen has there. `.miniEndTop` keeps both
      // buttons small so they don't collide with a screen's own masthead.
      floatingActionButtonLocation: FloatingActionButtonLocation.miniEndTop,
      floatingActionButton: showDebugLogs
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                  const SizedBox(width: AppSpacing.xs),
                ],
                FloatingActionButton.small(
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
      bottomNavigationBar: _DossierNavBar(
        tabs: _tabsFor(context.l10n),
        currentIndex: navigationShell.currentIndex,
        onTap: _onTap,
      ),
    );
  }
}

// ── Bespoke bottom rail ──────────────────────────────────────────────────────

class _DossierNavBar extends StatelessWidget {
  const _DossierNavBar({
    required this.tabs,
    required this.currentIndex,
    required this.onTap,
  });

  final List<_TabSpec> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.18),
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xs,
          right: AppSpacing.xs,
          top: AppSpacing.xs,
          bottom: bottom + AppSpacing.xs,
        ),
        child: Row(
          children: [
            for (int i = 0; i < tabs.length; i++)
              Expanded(
                child: _NavItem(
                  tab: tabs[i],
                  active: i == currentIndex,
                  onTap: () => onTap(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.active,
    required this.onTap,
  });

  final _TabSpec tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color color =
        active ? AppColors.brandPrimary : theme.colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.brandPrimary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: AppRadii.largeAll,
                ),
                child: Icon(
                  active ? tab.iconFilled : tab.iconOutlined,
                  size: 22,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 11,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({
    required this.label,
    required this.iconOutlined,
    required this.iconFilled,
  });
  final String label;
  final IconData iconOutlined;
  final IconData iconFilled;
}
