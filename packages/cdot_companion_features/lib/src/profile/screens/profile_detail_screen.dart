import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app_catalog/widgets/app_icon.dart';
import '../../common/error_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../../device/state/device_summary_providers.dart';
import '../models/android_profile.dart';
import '../state/profile_providers.dart';

/// The management profile applied to this device — presented as a "policy
/// dossier": what IT configured, which apps are pushed, and what is restricted.
class ProfileDetailScreen extends ConsumerWidget {
  const ProfileDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final profileAsync = ref.watch(deviceProfileProvider);

    return AppScaffold(
      appBar: AppAppBar(title: l10n.profileTitle),
      body: RefreshIndicator(
        onRefresh: () => retryDeviceData(ref),
        child: profileAsync.when(
          loading: () => AppLoadingView(
            shape: LoadingShape.dossier,
            semanticsLabel: l10n.commonLoading,
          ),
          error: (e, _) => ErrorPresentation.view(
            l10n,
            e,
            fallbackTitle: l10n.profileErrorTitle,
            onRetry: () => retryDeviceData(ref),
          ),
          data: (p) => _Report(profile: p),
        ),
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.profile});
  final AndroidProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final common = profile.commonSettings;
    final themePolicy = profile.theme;
    final passcode = profile.passcode;
    final restrictions = profile.restrictions;

    int step = 0;
    int sectionNo = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );
    Widget section(String label, Widget child) {
      sectionNo++;
      final int n = sectionNo;
      return reveal(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionRule(index: n, label: label),
              const SizedBox(height: AppSpacing.xs),
              child,
            ],
          ),
        ),
      );
    }

    final published = (profile.status ?? '').toUpperCase() == 'PUBLISHED';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        reveal(
          DossierMasthead(
            eyebrow: l10n.profileTitle,
            title: profile.name ?? l10n.profileFallbackName,
            subtitle: profile.description,
            statusTone: published ? DossierTone.success : DossierTone.warning,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        reveal(_posture(context)),

        // ── Support ─────────────────────────────────────────────────────
        if (_hasSupport)
          section(l10n.sectionSupport, _SupportBlock(profile: profile)),

        // ── General settings ────────────────────────────────────────────
        if (common != null)
          section(
            l10n.sectionGeneralSettings,
            SpecList(
              items: [
                if (common.defaultAppPerms != null)
                  Spec(
                    l10n.specAppPermissions,
                    prettyToken(common.defaultAppPerms!),
                  ),
                if (common.disableScreenCapture != null)
                  Spec(
                    l10n.specScreenCapture,
                    common.disableScreenCapture!
                        ? l10n.valueBlocked
                        : l10n.valueAllowed,
                  ),
                if (common.systemUpdate != null)
                  Spec(
                    l10n.specSystemUpdates,
                    prettyToken(common.systemUpdate!),
                  ),
                if (common.systemUpdateScheduleFrom != null &&
                    common.systemUpdateScheduleTo != null)
                  Spec(
                    l10n.specUpdateWindow,
                    '${common.systemUpdateScheduleFrom} – ${common.systemUpdateScheduleTo}',
                  ),
                if (common.freezePeriods.isNotEmpty)
                  Spec(
                    l10n.specFreezePeriods,
                    common.freezePeriods
                        .map(
                          (f) =>
                              '${f.startLabel ?? '?'} → ${f.endLabel ?? '?'}',
                        )
                        .join(',  '),
                  ),
              ],
            ),
          ),

        // ── Appearance ──────────────────────────────────────────────────
        if (themePolicy != null)
          section(
            l10n.sectionAppearance,
            SpecList(
              items: [
                if (themePolicy.iconSize != null)
                  Spec(l10n.specIconSize, prettyToken(themePolicy.iconSize!)),
                if (themePolicy.screenOrientation != null)
                  Spec(
                    l10n.specOrientation,
                    prettyToken(themePolicy.screenOrientation!),
                  ),
                if (themePolicy.screenSignature != null)
                  Spec(l10n.specSignature, themePolicy.screenSignature!),
              ],
            ),
          ),

        // ── Passcode ────────────────────────────────────────────────────
        if (passcode != null)
          section(
            l10n.sectionPasscode,
            SpecList(
              items: [
                if (passcode.complexity != null)
                  Spec(l10n.specComplexity, prettyToken(passcode.complexity!)),
                if (passcode.strongAuthRequiredTimeout != null)
                  Spec(
                    l10n.specStrongAuthTimeout,
                    prettyToken(passcode.strongAuthRequiredTimeout!),
                  ),
              ],
            ),
          ),

        // ── Managed apps ────────────────────────────────────────────────
        if (profile.applications.isNotEmpty)
          section(
            l10n.sectionManagedApps(profile.applications.length),
            _AppList(apps: profile.applications),
          ),

        // ── Restrictions ────────────────────────────────────────────────
        if (restrictions != null && restrictions.entries.isNotEmpty)
          section(
            l10n.sectionRestrictions,
            _RestrictionGrid(entries: restrictions.entries),
          ),
      ],
    );
  }

  bool get _hasSupport =>
      (profile.shortSupportMessage ?? '').isNotEmpty ||
      (profile.longSupportMessage ?? '').isNotEmpty;

  Widget _posture(BuildContext context) {
    final l10n = context.l10n;
    final published = (profile.status ?? '').toUpperCase() == 'PUBLISHED';
    final detail = [
      if (profile.version != null) 'v${profile.version}',
      if (profile.deviceCount != null)
        l10n.profileDeviceCount(profile.deviceCount!),
      if (profile.modificationTime != null)
        l10n.profileUpdatedOn(
          DateFormat.yMMMd(l10n.localeName).format(profile.modificationTime!),
        ),
    ].join('  ·  ');

    return PostureBanner(
      tone: DossierTone.brand,
      icon: Icons.verified_rounded,
      title: profile.managementMode != null
          ? l10n.profileManagedByOrgWithMode(profile.managementMode!)
          : l10n.profileManagedByOrg,
      detail: detail.isEmpty ? null : detail,
      trailing: profile.status != null
          ? DossierTag(
              label: prettyToken(profile.status!),
              tone: published ? DossierTone.success : DossierTone.warning,
            )
          : null,
    );
  }
}

// ── Support block ────────────────────────────────────────────────────────────

class _SupportBlock extends StatelessWidget {
  const _SupportBlock({required this.profile});
  final AndroidProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((profile.shortSupportMessage ?? '').isNotEmpty)
          Text(
            profile.shortSupportMessage!,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        if ((profile.longSupportMessage ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            profile.longSupportMessage!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

// ── Managed apps ─────────────────────────────────────────────────────────────

class _AppList extends StatelessWidget {
  const _AppList({required this.apps});
  final List<ApplicationPolicy> apps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (int i = 0; i < apps.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              // Aligned under the row title, past the icon tile.
              indent: 36 + AppSpacing.sm,
              color: theme.colorScheme.outline.withValues(alpha: 0.12),
            ),
          _AppRow(app: apps[i]),
        ],
      ],
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({required this.app});
  final ApplicationPolicy app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, tone) = _install(context.l10n, app.installType);

    final name = app.applicationName ??
        app.packageName ??
        context.l10n.appDetailTitle;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          // The device's own launcher icon, where the package is installed
          // here; a monogram otherwise. Smaller than the apps screen's tile —
          // this is a policy list, and the artwork is supporting evidence.
          AppIcon(packageName: app.packageName, label: name, size: 36),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (app.applicationVersion != null)
                      'v${app.applicationVersion}',
                    if (app.packageName != null) app.packageName!,
                  ].join('  ·  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          DossierTag(label: label, tone: tone),
        ],
      ),
    );
  }

  (String, DossierTone) _install(AppLocalizations l10n, String? type) {
    switch (type) {
      case 'FORCE_INSTALLED':
        return (l10n.installTypeRequired, DossierTone.info);
      case 'INSTALL_REMOVABLE':
        return (l10n.installTypeInstalled, DossierTone.success);
      case 'AVAILABLE':
        return (l10n.installTypeAvailable, DossierTone.neutral);
      case 'BLOCKED':
        return (l10n.installTypeBlocked, DossierTone.danger);
      case null:
        return (l10n.valueUnknown, DossierTone.neutral);
      default:
        return (prettyToken(type), DossierTone.neutral);
    }
  }
}

// ── Restrictions ─────────────────────────────────────────────────────────────

class _RestrictionGrid extends StatelessWidget {
  const _RestrictionGrid({required this.entries});
  final List<RestrictionEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final e in entries)
          DossierTag(
            label: e.label,
            tone: e.blocked ? DossierTone.danger : DossierTone.success,
            icon: e.blocked ? Icons.block_rounded : Icons.check_circle_rounded,
          ),
      ],
    );
  }
}
