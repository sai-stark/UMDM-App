import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../common/widgets/dossier.dart';
import '../../device/services/uemb_api_client.dart';
import '../models/android_profile.dart';
import '../state/profile_providers.dart';

/// The management profile applied to this device — presented as a "policy
/// dossier": what IT configured, which apps are pushed, and what is restricted.
class ProfileDetailScreen extends ConsumerWidget {
  const ProfileDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(deviceProfileProvider);

    return AppScaffold(
      appBar: const AppAppBar(title: 'Management profile'),
      body: profileAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: DeviceIdentityException.titleFor(e, 'Could not load profile'),
          message: e.toString(),
          onRetry: () => ref.invalidate(deviceProfileProvider),
        ),
        data: (p) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(deviceProfileProvider),
          child: _Report(profile: p),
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
            eyebrow: 'Management profile',
            title: profile.name ?? 'Profile',
            subtitle: profile.description,
            statusTone: published ? DossierTone.success : DossierTone.warning,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        reveal(_posture(context)),

        // ── Support ─────────────────────────────────────────────────────
        if (_hasSupport) section('Support', _SupportBlock(profile: profile)),

        // ── General settings ────────────────────────────────────────────
        if (common != null)
          section(
            'General settings',
            SpecList(
              items: [
                if (common.defaultAppPerms != null)
                  Spec('App permissions', prettyToken(common.defaultAppPerms!)),
                if (common.disableScreenCapture != null)
                  Spec(
                    'Screen capture',
                    common.disableScreenCapture! ? 'Blocked' : 'Allowed',
                  ),
                if (common.systemUpdate != null)
                  Spec('System updates', prettyToken(common.systemUpdate!)),
                if (common.systemUpdateScheduleFrom != null &&
                    common.systemUpdateScheduleTo != null)
                  Spec(
                    'Update window',
                    '${common.systemUpdateScheduleFrom} – ${common.systemUpdateScheduleTo}',
                  ),
                if (common.freezePeriods.isNotEmpty)
                  Spec(
                    'Freeze periods',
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
            'Appearance',
            SpecList(
              items: [
                if (themePolicy.iconSize != null)
                  Spec('Icon size', prettyToken(themePolicy.iconSize!)),
                if (themePolicy.screenOrientation != null)
                  Spec(
                    'Orientation',
                    prettyToken(themePolicy.screenOrientation!),
                  ),
                if (themePolicy.screenSignature != null)
                  Spec('Signature', themePolicy.screenSignature!),
              ],
            ),
          ),

        // ── Passcode ────────────────────────────────────────────────────
        if (passcode != null)
          section(
            'Passcode',
            SpecList(
              items: [
                if (passcode.complexity != null)
                  Spec('Complexity', prettyToken(passcode.complexity!)),
                if (passcode.strongAuthRequiredTimeout != null)
                  Spec(
                    'Strong-auth timeout',
                    prettyToken(passcode.strongAuthRequiredTimeout!),
                  ),
              ],
            ),
          ),

        // ── Managed apps ────────────────────────────────────────────────
        if (profile.applications.isNotEmpty)
          section(
            'Managed apps · ${profile.applications.length}',
            _AppList(apps: profile.applications),
          ),

        // ── Restrictions ────────────────────────────────────────────────
        if (restrictions != null && restrictions.entries.isNotEmpty)
          section(
            'Restrictions',
            _RestrictionGrid(entries: restrictions.entries),
          ),
      ],
    );
  }

  bool get _hasSupport =>
      (profile.shortSupportMessage ?? '').isNotEmpty ||
      (profile.longSupportMessage ?? '').isNotEmpty;

  Widget _posture(BuildContext context) {
    final published = (profile.status ?? '').toUpperCase() == 'PUBLISHED';
    final detail = [
      if (profile.version != null) 'v${profile.version}',
      if (profile.deviceCount != null) '${profile.deviceCount} devices',
      if (profile.modificationTime != null)
        'updated ${DateFormat.yMMMd().format(profile.modificationTime!)}',
    ].join('  ·  ');

    return PostureBanner(
      tone: DossierTone.brand,
      icon: Icons.verified_rounded,
      title: profile.managementMode != null
          ? '${profile.managementMode} · managed by your organization'
          : 'Managed by your organization',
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
    final (label, tone) = _install(app.installType);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.applicationName ?? app.packageName ?? 'App',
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

  (String, DossierTone) _install(String? type) {
    switch (type) {
      case 'FORCE_INSTALLED':
        return ('Required', DossierTone.info);
      case 'INSTALL_REMOVABLE':
        return ('Installed', DossierTone.success);
      case 'AVAILABLE':
        return ('Available', DossierTone.neutral);
      case 'BLOCKED':
        return ('Blocked', DossierTone.danger);
      default:
        return (prettyToken(type ?? 'Unknown'), DossierTone.neutral);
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
