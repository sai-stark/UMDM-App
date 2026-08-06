import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/state/account_providers.dart';
import '../../common/error_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../../device/state/device_providers.dart';
import '../../device/state/unenroll_providers.dart';
import '../state/settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({
    super.key,
    this.onAboutTap,
    this.onSecurityDebugTap,
    this.onNetworkLogsTap,
    this.onAccountTap,
    this.onSignOut,
  });

  final VoidCallback? onAboutTap;
  final VoidCallback? onSecurityDebugTap;
  final VoidCallback? onNetworkLogsTap;

  /// Opens the full account record. Null in a host that has no route for it.
  final VoidCallback? onAccountTap;
  final VoidCallback? onSignOut;

  // Language + notification-toggle rows sit behind a 20px icon, so their
  // hairline starts closer in than a nav row's.
  static const double _controlIndent = AppSpacing.md + 20 + AppSpacing.sm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final localeNotifier = ref.read(localeProvider.notifier);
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
      appBar: AppAppBar(title: l10n.settingsTitle),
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
                reveal(_AccountCard(onTap: onAccountTap)),
                reveal(
                  block(
                    l10n.settingsSectionAppearance,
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
                    l10n.settingsSectionLanguage,
                    DossierGroup(
                      dividerIndent: _controlIndent,
                      children: [
                        _LanguageToggleRow(
                          value: locale,
                          onChanged: localeNotifier.set,
                        ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    l10n.settingsSectionNotifications,
                    DossierGroup(
                      dividerIndent: _controlIndent,
                      children: [
                        for (final entry in prefs.entries)
                          _ToggleRow(
                            icon: _iconForNotif(entry.key),
                            title: _labelFor(l10n, entry.key),
                            value: entry.value,
                            onChanged: (_) => prefsNotifier.toggle(entry.key),
                          ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    l10n.settingsSectionDataSync,
                    DossierGroup(
                      children: [
                        // Which console this device answers to. Pushed by
                        // managed configuration and not editable here — stating
                        // it is the whole job, so the row has no chevron and no
                        // tap target.
                        DossierNavRow(
                          icon: AppIcons.server,
                          title: l10n.settingsServerUrl,
                          subtitle: (config?.baseUrl.isNotEmpty ?? false)
                              ? config!.baseUrl
                              : l10n.valueUnknown,
                          tone: DossierTone.neutral,
                          trailing: const SizedBox.shrink(),
                        ),
                        DossierNavRow(
                          icon: AppIcons.sync,
                          title: l10n.settingsLastSynced,
                          subtitle: _formatLastSynced(l10n, lastSynced),
                          tone: DossierTone.neutral,
                          trailing: const SizedBox.shrink(),
                        ),
                        DossierNavRow(
                          icon: AppIcons.elapsed,
                          title: l10n.settingsSyncInterval,
                          subtitle: config != null
                              ? l10n.settingsSyncIntervalValue(
                                  config.syncIntervalSec,
                                )
                              : l10n.valueNone,
                          tone: DossierTone.neutral,
                          trailing: const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
                reveal(
                  block(
                    l10n.settingsSectionAbout,
                    DossierGroup(
                      children: [
                        DossierNavRow(
                          icon: AppIcons.info,
                          title: l10n.settingsAboutThisApp,
                          subtitle: l10n.settingsAppVersion,
                          onTap: onAboutTap,
                        ),
                        if (onSecurityDebugTap != null)
                          DossierNavRow(
                            icon: AppIcons.security,
                            title: l10n.settingsSecurityDebug,
                            subtitle: l10n.settingsSecurityDebugSubtitle,
                            tone: DossierTone.warning,
                            onTap: onSecurityDebugTap,
                          ),
                        if (debugMode && onNetworkLogsTap != null)
                          DossierNavRow(
                            icon: AppIcons.networkCheck,
                            title: l10n.settingsNetworkLogs,
                            subtitle: l10n.settingsNetworkLogsSubtitle,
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
                child: _UnenrollButton(onUnenrolled: onSignOut!),
              ),
            ),
        ],
      ),
    );
  }

  /// Human-friendly "time ago" for the last successful sync, with the absolute
  /// local time in parentheses. "Never" when nothing has been fetched yet.
  static String _formatLastSynced(AppLocalizations l10n, DateTime? at) {
    if (at == null) return l10n.lastSyncedNever;
    final diff = DateTime.now().difference(at);
    final String ago;
    if (diff.inSeconds < 60) {
      ago = l10n.lastSyncedJustNow;
    } else if (diff.inMinutes < 60) {
      ago = l10n.lastSyncedMinutes(diff.inMinutes);
    } else if (diff.inHours < 24) {
      ago = l10n.lastSyncedHours(diff.inHours);
    } else {
      ago = l10n.lastSyncedDays(diff.inDays);
    }
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp = '${two(local.day)}/${two(local.month)} '
        '${two(local.hour)}:${two(local.minute)}';
    return l10n.lastSyncedStamp(ago, stamp);
  }

  static String _labelFor(AppLocalizations l10n, String key) => switch (key) {
        'announcements' => l10n.notifAnnouncements,
        'compliance' => l10n.notifCompliance,
        'app_updates' => l10n.notifAppUpdates,
        _ => key,
      };

  static IconData _iconForNotif(String key) => switch (key) {
        'announcements' => AppIcons.announcement,
        'compliance' => AppIcons.verifiedUser,
        'app_updates' => AppIcons.systemUpdate,
        _ => AppIcons.notifications,
      };
}

// ── Account card ─────────────────────────────────────────────────────────────

/// Who this device is registered to, at the head of Settings.
///
/// It used to be a permanent "User details not available", which is a strange
/// thing for the app to say about the person holding the phone. The console
/// knows: the device summary names a Keycloak user, and that record carries
/// their name, email and whether the account still works.
///
/// The card states the two facts worth reading at a glance, name and email, and
/// opens the full record for the rest. Nothing here is editable, so the card is
/// a way in, not a form.
class _AccountCard extends ConsumerWidget {
  const _AccountCard({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final account = ref.watch(accountUserProvider);
    final user = account.valueOrNull;

    // Title and subtitle, in that order. Until the record arrives the card
    // keeps its shape and says only what is true so far, rather than flashing a
    // skeleton at the top of a screen that is otherwise instantly readable.
    final title = user?.fullName ?? l10n.settingsAccount;
    final subtitle = switch (account) {
      AsyncData(:final value) => value.email ?? value.username,
      // Nothing rather than a placeholder while the record is on its way: the
      // line is about to be filled in, and "loading" is not news.
      AsyncLoading() => null,
      _ => l10n.settingsAccountUnavailable,
    };
    final disabled = user?.enabled == false;

    // Only offered once there is a record to open. A tap that leads to an
    // error view is worse than a card that is plainly not a button yet.
    final open = user == null ? null : onTap;

    final card = DecoratedBox(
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
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: AppRadii.mediumAll,
              ),
              child: user?.initials == null
                  ? Icon(
                      AppIcons.user,
                      color: theme.colorScheme.onSurfaceVariant,
                      size: 24,
                    )
                  : Text(
                      user!.initials!,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  // A locked-out account explains a problem the user is
                  // probably already having, so it is said here and not only
                  // one tap deeper.
                  if (disabled) ...[
                    const SizedBox(height: AppSpacing.xs),
                    DossierTag(
                      label: l10n.accountValueDisabled,
                      tone: DossierTone.warning,
                      icon: AppIcons.userBlocked,
                    ),
                  ],
                ],
              ),
            ),
            if (open != null)
              Icon(
                AppIcons.chevronRight,
                color: theme.colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );

    if (open == null) return card;

    return Semantics(
      button: true,
      label: l10n.settingsAccountOpen,
      child: InkWell(
        onTap: open,
        borderRadius: AppRadii.cardAll,
        child: card,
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
    final l10n = context.l10n;
    final opts = [
      (ThemeMode.system, AppIcons.themeAuto, l10n.themeAuto),
      (ThemeMode.light, AppIcons.themeLight, l10n.themeLight),
      (ThemeMode.dark, AppIcons.themeDark, l10n.themeDark),
    ];

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Icon(
              AppIcons.appearance,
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

// ── Language toggle ──────────────────────────────────────────────────────────

/// Two-state language switch: English or हिन्दी, nothing else.
///
/// A list of radio rows is the right control for an open-ended set; with two
/// shipped languages and English as the default it was three rows to express
/// one binary choice. Both languages stay visible and labelled in their own
/// script, so the control never depends on colour alone to say which is live.
class _LanguageToggleRow extends StatelessWidget {
  const _LanguageToggleRow({required this.value, required this.onChanged});

  final Locale value;
  final ValueChanged<Locale> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Icon(
              AppIcons.language,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: AppRadii.mediumAll,
                border: Border.all(
                  color: theme.colorScheme.outline.withValues(alpha: 0.24),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Row(
                  children: [
                    Expanded(
                      child: _LanguageSegment(
                        label: l10n.languageEnglish,
                        selected: value.languageCode == 'en',
                        onTap: () => onChanged(const Locale('en')),
                      ),
                    ),
                    Expanded(
                      child: _LanguageSegment(
                        label: l10n.languageHindi,
                        selected: value.languageCode == 'hi',
                        onTap: () => onChanged(const Locale('hi')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageSegment extends StatelessWidget {
  const _LanguageSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: AppRadii.smallAll,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : AppMotion.micro,
          curve: AppMotion.standardCurve,
          // 42 + the 3dp track padding on each side clears the 48dp target.
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? theme.colorScheme.surface : Colors.transparent,
            borderRadius: AppRadii.smallAll,
            border: selected
                ? Border.all(
                    color: AppColors.brandPrimary.withValues(alpha: 0.45),
                  )
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: selected
                  ? AppColors.brandPrimary
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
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

/// The pinned unenroll control.
///
/// Its own widget because unenrolling is the one destructive, irreversible
/// action in the app and needs three things a plain callback can't give it:
/// a confirmation, a busy state while the DELETE is in flight (the request can
/// sit for the full HTTP timeout), and somewhere to put the failure. The local
/// sign-out only runs once the console has actually dropped the record — see
/// [unenrollDevice].
class _UnenrollButton extends ConsumerStatefulWidget {
  const _UnenrollButton({required this.onUnenrolled});

  /// Tears down the local session and returns the user to enrollment. Called
  /// only after a confirmed server-side delete.
  final VoidCallback onUnenrolled;

  @override
  ConsumerState<_UnenrollButton> createState() => _UnenrollButtonState();
}

class _UnenrollButtonState extends ConsumerState<_UnenrollButton> {
  bool _busy = false;

  Future<void> _confirmAndUnenroll() async {
    final l10n = context.l10n;

    final confirmed = await AppDialog.show<bool>(
      context,
      title: l10n.settingsUnenrollConfirmTitle,
      body: l10n.settingsUnenrollConfirmBody,
      actions: [
        AppDialogAction(
          label: l10n.actionCancel,
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).pop(false),
        ),
        AppDialogAction(
          label: l10n.settingsUnenroll,
          isDestructive: true,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await unenrollDevice(ref);
      if (!mounted) return;
      widget.onUnenrolled();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      // The device is still enrolled — say what went wrong and leave the
      // button where it was, rather than navigating away as if it worked.
      final copy = ErrorPresentation.of(
        l10n,
        e,
        l10n.settingsUnenrollFailedTitle,
      );
      await AppDialog.show<void>(
        context,
        title: copy.title,
        body: copy.message,
        actions: [
          AppDialogAction(
            label: l10n.actionGoBack,
            isPrimary: true,
            onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
          ),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppButton(
      label: context.l10n.settingsUnenroll,
      onPressed: _busy ? null : _confirmAndUnenroll,
      variant: AppButtonVariant.destructive,
      expand: true,
      loading: _busy,
      leading: AppIcons.signOut,
    );
  }
}
