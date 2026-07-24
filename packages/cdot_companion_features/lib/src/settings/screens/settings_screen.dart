import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/widgets/dossier.dart';
import '../../device/state/device_providers.dart';
import '../state/settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    this.onAboutTap,
    this.onSecurityDebugTap,
    this.onNetworkLogsTap,
    this.onSignOut,
  });

  final VoidCallback? onAboutTap;
  final VoidCallback? onSecurityDebugTap;
  final VoidCallback? onNetworkLogsTap;
  final VoidCallback? onSignOut;

  // Language + notification-toggle rows sit behind a 20px icon, so their
  // hairline starts closer in than a nav row's.
  static const double _controlIndent = AppSpacing.md + 20 + AppSpacing.sm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final prefs = ref.watch(notificationPrefsProvider);
    final prefsNotifier = ref.read(notificationPrefsProvider.notifier);
    final config = ref.watch(mdmConfigProvider).value;
    final debugMode = config?.debugMode ?? false;
    final lastSynced = ref.watch(lastSyncedProvider);
    // Unenroll is only meaningful inside a managed work profile — a fully-
    // managed (device owner) or personal-profile install must not show it.
    final isWorkProfile =
        ref.watch(workProfileStatusProvider).valueOrNull?.profileOwner ?? false;
    final bottom = MediaQuery.of(context).padding.bottom;

    int step = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 50 * step++),
          child: child,
        );

    Widget block(String label, Widget group) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.lg),
            SectionRule(label: label),
            const SizedBox(height: AppSpacing.xs),
            group,
          ],
        );

    return AppScaffold(
      appBar: const AppAppBar(title: 'Settings'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              children: [
                reveal(const _AccountCard()),
                reveal(
                  block(
                    'Appearance',
                    DossierGroup(
                      dividerIndent: _controlIndent,
                      children: [
                        _ThemeSegmentedRow(
                          value: themeMode,
                          onChanged: (v) =>
                              ref.read(themeModeProvider.notifier).state = v,
                        ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    'Language',
                    DossierGroup(
                      dividerIndent: _controlIndent,
                      children: [
                        _RadioRow<Locale?>(
                          icon: Icons.translate_rounded,
                          title: 'System default',
                          value: null,
                          group: locale,
                          onChanged: (v) =>
                              ref.read(localeProvider.notifier).state = v,
                        ),
                        _RadioRow<Locale?>(
                          icon: Icons.language_rounded,
                          title: 'English',
                          value: const Locale('en'),
                          group: locale,
                          onChanged: (v) =>
                              ref.read(localeProvider.notifier).state = v,
                        ),
                        _RadioRow<Locale?>(
                          icon: Icons.language_rounded,
                          title: 'हिन्दी (Hindi)',
                          value: const Locale('hi'),
                          group: locale,
                          onChanged: (v) =>
                              ref.read(localeProvider.notifier).state = v,
                        ),
                        _RadioRow<Locale?>(
                          icon: Icons.language_rounded,
                          title: 'తెలుగు (Telugu)',
                          value: const Locale('te'),
                          group: locale,
                          onChanged: (v) =>
                              ref.read(localeProvider.notifier).state = v,
                        ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    'Notifications',
                    DossierGroup(
                      dividerIndent: _controlIndent,
                      children: [
                        for (final entry in prefs.entries)
                          _ToggleRow(
                            icon: _iconForNotif(entry.key),
                            title: _labelFor(entry.key),
                            value: entry.value,
                            onChanged: (_) => prefsNotifier.toggle(entry.key),
                          ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    'Data & Sync',
                    DossierGroup(
                      children: [
                        DossierNavRow(
                          icon: Icons.sync_rounded,
                          title: 'Last synced',
                          subtitle: _formatLastSynced(lastSynced),
                          tone: DossierTone.neutral,
                          trailing: const SizedBox.shrink(),
                        ),
                        DossierNavRow(
                          icon: Icons.timelapse_rounded,
                          title: 'Sync interval',
                          subtitle: config != null
                              ? 'Cached data refreshes every '
                                  '${config.syncIntervalSec}s'
                              : '—',
                          tone: DossierTone.neutral,
                          trailing: const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    'About',
                    DossierGroup(
                      children: [
                        DossierNavRow(
                          icon: Icons.info_outline_rounded,
                          title: 'About this app',
                          subtitle: 'C-DOT MDM v1.0.0',
                          onTap: onAboutTap,
                        ),
                        if (onSecurityDebugTap != null)
                          DossierNavRow(
                            icon: Icons.security_rounded,
                            title: 'Security debug',
                            subtitle: 'Keystore, DPoP & integrity (debug)',
                            tone: DossierTone.warning,
                            onTap: onSecurityDebugTap,
                          ),
                        if (debugMode && onNetworkLogsTap != null)
                          DossierNavRow(
                            icon: Icons.network_ping_rounded,
                            title: 'Network logs',
                            subtitle: 'Raw payloads & connection history',
                            tone: DossierTone.neutral,
                            onTap: onNetworkLogsTap,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),

          // ── Unenroll (pinned, work profile only) ──────────────────────
          if (onSignOut != null && isWorkProfile)
            DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context)
                        .colorScheme
                        .outline
                        .withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm + bottom,
                ),
                child: AppButton(
                  label: 'UnEnroll',
                  onPressed: onSignOut,
                  variant: AppButtonVariant.destructive,
                  expand: true,
                  leading: Icons.logout_rounded,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Human-friendly "time ago" for the last successful sync, with the absolute
  /// local time in parentheses. "Never" when nothing has been fetched yet.
  static String _formatLastSynced(DateTime? at) {
    if (at == null) return 'Never — no data fetched yet';
    final diff = DateTime.now().difference(at);
    final String ago;
    if (diff.inSeconds < 60) {
      ago = 'Just now';
    } else if (diff.inMinutes < 60) {
      ago = '${diff.inMinutes} min ago';
    } else if (diff.inHours < 24) {
      ago = '${diff.inHours} hr ago';
    } else {
      ago = '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
    }
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${two(local.day)}/${two(local.month)} '
        '${two(local.hour)}:${two(local.minute)}';
    return '$ago  ·  $stamp';
  }

  static String _labelFor(String key) => switch (key) {
        'announcements' => 'Announcements',
        'compliance' => 'Compliance reminders',
        'app_updates' => 'App update alerts',
        'maintenance' => 'Maintenance windows',
        _ => key,
      };

  static IconData _iconForNotif(String key) => switch (key) {
        'announcements' => Icons.campaign_outlined,
        'compliance' => Icons.verified_user_outlined,
        'app_updates' => Icons.system_update_outlined,
        'maintenance' => Icons.build_circle_outlined,
        _ => Icons.notifications_outlined,
      };
}

// ── Account card ─────────────────────────────────────────────────────────────

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: AppRadii.cardAll,
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.18),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: AppRadii.mediumAll,
              ),
              child: Icon(
                Icons.person_outline_rounded,
                color: theme.colorScheme.onSurfaceVariant,
                size: 24,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Account',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'User details not available',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Theme segment row ────────────────────────────────────────────────────────

class _ThemeSegmentedRow extends StatelessWidget {
  const _ThemeSegmentedRow({required this.value, required this.onChanged});
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const opts = [
      (ThemeMode.system, Icons.brightness_auto_rounded, 'Auto'),
      (ThemeMode.light, Icons.light_mode_rounded, 'Light'),
      (ThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
    ];

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Icon(
              Icons.palette_outlined,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text('Theme', style: theme.textTheme.bodyMedium),
          const Spacer(),
          ...opts.map((opt) {
            final (mode, icon, label) = opt;
            final bool selected = value == mode;
            return GestureDetector(
              onTap: () => onChanged(mode),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                margin: const EdgeInsets.only(left: 4),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.brandPrimary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: AppRadii.smallAll,
                  border: selected
                      ? Border.all(
                          color: AppColors.brandPrimary.withValues(alpha: 0.3),
                        )
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: selected
                          ? AppColors.brandPrimary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: selected
                            ? AppColors.brandPrimary
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ── Radio row ────────────────────────────────────────────────────────────────

class _RadioRow<T> extends StatelessWidget {
  const _RadioRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.group,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final T value;
  final T group;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool selected = value == group;

    return InkWell(
      onTap: () => onChanged(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected
                  ? AppColors.brandPrimary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected ? AppColors.brandPrimary : null,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_rounded,
                size: 18,
                color: AppColors.brandPrimary,
              ),
          ],
        ),
      ),
    );
  }
}

// ── Toggle row ───────────────────────────────────────────────────────────────

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xxs,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(title, style: theme.textTheme.bodyMedium)),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.brandPrimary,
            activeThumbColor: Colors.white,
          ),
        ],
      ),
    );
  }
}
