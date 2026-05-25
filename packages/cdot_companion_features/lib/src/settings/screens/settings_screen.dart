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

    return AppScaffold(
      appBar: const AppAppBar(title: 'Settings'),
      body: ListView(
        children: [
          const AppSectionHeader(label: 'Account'),
          AppListTile(
            title: user.displayName,
            subtitle: user.email,
            leading: AppAvatar(initials: user.initials),
            trailing: onSignOut == null
                ? null
                : AppButton(
                    label: 'Sign out',
                    onPressed: onSignOut,
                    variant: AppButtonVariant.tertiary,
                    size: AppButtonSize.small,
                  ),
          ),
          const AppSectionHeader(label: 'Appearance'),
          _RadioTile<ThemeMode>(
            title: 'System default',
            value: ThemeMode.system,
            group: themeMode,
            onChanged: (v) =>
                ref.read(themeModeProvider.notifier).state = v,
          ),
          _RadioTile<ThemeMode>(
            title: 'Light',
            value: ThemeMode.light,
            group: themeMode,
            onChanged: (v) =>
                ref.read(themeModeProvider.notifier).state = v,
          ),
          _RadioTile<ThemeMode>(
            title: 'Dark',
            value: ThemeMode.dark,
            group: themeMode,
            onChanged: (v) =>
                ref.read(themeModeProvider.notifier).state = v,
          ),
          const AppSectionHeader(label: 'Language'),
          _RadioTile<Locale?>(
            title: 'System default',
            value: null,
            group: locale,
            onChanged: (v) => ref.read(localeProvider.notifier).state = v,
          ),
          _RadioTile<Locale?>(
            title: 'English',
            value: const Locale('en'),
            group: locale,
            onChanged: (v) => ref.read(localeProvider.notifier).state = v,
          ),
          _RadioTile<Locale?>(
            title: 'हिन्दी (Hindi)',
            value: const Locale('hi'),
            group: locale,
            onChanged: (v) => ref.read(localeProvider.notifier).state = v,
          ),
          _RadioTile<Locale?>(
            title: 'తెలుగు (Telugu)',
            value: const Locale('te'),
            group: locale,
            onChanged: (v) => ref.read(localeProvider.notifier).state = v,
          ),
          const AppSectionHeader(label: 'Notifications'),
          for (final entry in prefs.entries)
            SwitchListTile.adaptive(
              title: Text(_labelFor(entry.key)),
              value: entry.value,
              onChanged: (_) => prefsNotifier.toggle(entry.key),
            ),
          const AppSectionHeader(label: 'About'),
          AppListTile(
            title: 'About this app',
            trailing: const Icon(Icons.chevron_right),
            onTap: onAboutTap,
          ),
          if (onSecurityDebugTap != null)
            AppListTile(
              title: 'Security debug',
              subtitle: 'Hardware keystore, DPoP, integrity (debug only)',
              trailing: const Icon(Icons.chevron_right),
              onTap: onSecurityDebugTap,
            ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  static String _labelFor(String key) {
    switch (key) {
      case 'announcements':
        return 'Announcements';
      case 'compliance':
        return 'Compliance reminders';
      case 'app_updates':
        return 'App update alerts';
      case 'maintenance':
        return 'Maintenance windows';
    }
    return key;
  }
}

class _RadioTile<T> extends StatelessWidget {
  const _RadioTile({
    required this.title,
    required this.value,
    required this.group,
    required this.onChanged,
  });

  final String title;
  final T value;
  final T group;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return RadioListTile<T>(
      title: Text(title),
      value: value,
      groupValue: group,
      onChanged: (v) {
        if (v != null || null is T) onChanged(v as T);
      },
    );
  }
}
