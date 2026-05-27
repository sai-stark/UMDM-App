import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/state/home_providers.dart';
import '../state/settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    this.onAboutTap,
    this.onSecurityDebugTap,
    this.onSignOut,
  });

  final VoidCallback? onAboutTap;
  final VoidCallback? onSecurityDebugTap;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(mockCurrentUserProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final prefs = ref.watch(notificationPrefsProvider);
    final prefsNotifier = ref.read(notificationPrefsProvider.notifier);
    final ThemeData theme = Theme.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;

    return AppScaffold(
      appBar: const AppAppBar(title: 'Settings'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              children: [
                // ── Profile card ──────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E1B4B), Color(0xFF312E81)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: AppRadii.largeAll,
                    ),
                    child: Row(
                      children: [
                        AppAvatar(
                          initials: user.initials,
                          size: AppAvatarSize.large,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.email,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: AppRadii.smallAll,
                                ),
                                child: Text(
                                  user.department ?? 'C-DOT',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.verified_rounded,
                          color: Colors.white.withValues(alpha: 0.5),
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Appearance ────────────────────────────────────────
                const AppSectionHeader(label: 'Appearance'),
                _SettingsGroup(
                  children: [
                    _ThemeSegmentedRow(
                      value: themeMode,
                      onChanged: (v) =>
                          ref.read(themeModeProvider.notifier).state = v,
                    ),
                  ],
                ),

                // ── Language ──────────────────────────────────────────
                const AppSectionHeader(label: 'Language'),
                _SettingsGroup(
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

                // ── Notifications ─────────────────────────────────────
                const AppSectionHeader(label: 'Notifications'),
                _SettingsGroup(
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

                // ── About ─────────────────────────────────────────────
                const AppSectionHeader(label: 'About'),
                _SettingsGroup(
                  children: [
                    _NavRow(
                      icon: Icons.info_outline_rounded,
                      title: 'About this app',
                      subtitle: 'C-DOT MDM v1.0.0',
                      onTap: onAboutTap,
                    ),
                    if (onSecurityDebugTap != null)
                      _NavRow(
                        icon: Icons.security_rounded,
                        title: 'Security debug',
                        subtitle: 'Keystore, DPoP & integrity (debug only)',
                        onTap: onSecurityDebugTap,
                        iconColor: AppColors.warning,
                      ),
                  ],
                ),

                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),

          // ── Sign out button (pinned bottom) ───────────────────────
          if (onSignOut != null)
            Container(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm + bottom,
              ),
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
              child: AppButton(
                label: 'Sign out',
                onPressed: onSignOut,
                variant: AppButtonVariant.destructive,
                size: AppButtonSize.medium,
                expand: true,
                leading: Icons.logout_rounded,
              ),
            ),
        ],
      ),
    );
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

// ── Settings group container ───────────────────────────────────────────────────

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: ClipRRect(
        borderRadius: AppRadii.largeAll,
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: AppRadii.largeAll,
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.15),
            ),
          ),
          child: Column(
            children: [
              for (int i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Divider(
                    height: 1,
                    indent: AppSpacing.md,
                    endIndent: 0,
                    color: theme.colorScheme.outline.withValues(alpha: 0.12),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Theme segment row ──────────────────────────────────────────────────────────

class _ThemeSegmentedRow extends StatelessWidget {
  const _ThemeSegmentedRow({required this.value, required this.onChanged});
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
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
          Text(
            'Theme',
            style: theme.textTheme.bodyMedium,
          ),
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
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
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

// ── Radio row ──────────────────────────────────────────────────────────────────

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
    final ThemeData theme = Theme.of(context);
    final bool selected = value == group;

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: AppRadii.mediumAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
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
                  fontWeight:
                      selected ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
            if (selected)
              Icon(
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

// ── Toggle row ─────────────────────────────────────────────────────────────────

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
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(title, style: theme.textTheme.bodyMedium),
          ),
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

// ── Navigation row ─────────────────────────────────────────────────────────────

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.mediumAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: iconColor ?? theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyMedium),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
