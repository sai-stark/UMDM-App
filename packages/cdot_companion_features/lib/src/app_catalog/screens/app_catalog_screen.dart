import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/error_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../../device/state/device_summary_providers.dart';
import '../models/device_application.dart';
import '../models/installed_app.dart';
import '../state/installed_apps_providers.dart';
import '../widgets/app_icon.dart';

/// Applications on this device, read in the order that matters to the person
/// holding it:
///
///   1. **Work apps** — what IT pushed, from the effective profile.
///   2. **Not synced** — on the handset, not yet in the console inventory.
///   3. **All apps** — the console inventory, system packages folded away.
///
/// Icons come from the device's own package manager; the console sends none.
/// See [appsViewProvider] for how the three sources are reconciled.
class AppCatalogScreen extends ConsumerStatefulWidget {
  const AppCatalogScreen({super.key, this.onOpenApp});

  /// Retained for router compatibility; device applications have no standalone
  /// detail page here, so rows are informational.
  final ValueChanged<String>? onOpenApp;

  @override
  ConsumerState<AppCatalogScreen> createState() => _AppCatalogScreenState();
}

class _AppCatalogScreenState extends ConsumerState<AppCatalogScreen> {
  /// System packages are collapsed by default — 200-odd RROs and providers
  /// would bury the apps someone actually recognises. Never removed, though:
  /// the disclosure below puts every one of them a tap away.
  bool _showSystem = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final viewAsync = ref.watch(appsViewProvider);

    return AppScaffold(
      appBar: AppAppBar(title: l10n.appsTitle),
      body: RefreshIndicator(
        // The console chain and the package manager are refreshed together:
        // pulling here is a request to re-check drift, and the local half is
        // not downstream of the device id, so the cascade would never reach it.
        onRefresh: () async {
          ref.invalidate(installedAppsProvider);
          await retryDeviceData(ref);
        },
        child: viewAsync.when(
          loading: () => AppLoadingView(
            shape: LoadingShape.dossier,
            semanticsLabel: l10n.commonLoading,
          ),
          error: (e, _) => ErrorPresentation.view(
            l10n,
            e,
            fallbackTitle: l10n.appsErrorTitle,
            onRetry: () => retryDeviceData(ref),
          ),
          data: _report,
        ),
      ),
    );
  }

  Widget _report(AppsView view) {
    final l10n = context.l10n;

    if (view.inventoryCount == 0 &&
        view.work.isEmpty &&
        view.unsynced.isEmpty) {
      return AppEmptyState(
        title: l10n.appsEmptyTitle,
        message: l10n.appsEmptyBody,
        icon: Icons.apps_outlined,
      );
    }

    int step = 0;
    int sectionNo = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );

    // Divider indent aligns the hairline under the row title, past the 40dp
    // icon tile.
    const groupIndent = AppSpacing.md + 40 + AppSpacing.sm;

    Widget section(String label, {String? caption, required Widget child}) {
      sectionNo++;
      final n = sectionNo;
      return reveal(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionRule(index: n, label: label),
              if (caption != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                _Caption(caption),
              ],
              const SizedBox(height: AppSpacing.sm),
              child,
            ],
          ),
        ),
      );
    }

    final header = <Widget>[
      reveal(
        DossierMasthead(
          eyebrow: l10n.appsEyebrowInstalled,
          title: l10n.appsCount(view.inventoryCount),
          subtitle: l10n.appsReportedByDevice,
        ),
      ),
      if (view.work.isNotEmpty)
        section(
          l10n.appsSectionWork(view.work.length),
          caption: l10n.appsWorkCaption,
          child: DossierGroup(
            dividerIndent: groupIndent,
            children: [for (final a in view.work) _WorkRow(app: a)],
          ),
        ),
      if (view.unsynced.isNotEmpty)
        section(
          l10n.appsSectionUnsynced(view.unsynced.length),
          caption: l10n.appsUnsyncedCaption,
          child: DossierGroup(
            dividerIndent: groupIndent,
            children: [for (final a in view.unsynced) _LocalRow(app: a)],
          ),
        ),
      if (view.inventoryCount > 0)
        section(
          l10n.appsSectionAll(view.inventoryCount),
          child: const SizedBox.shrink(),
        ),
    ];

    // The inventory can run past 250 rows, so it is a sliver list rather than
    // another Column: rows build as they scroll into view instead of all at
    // once behind the first frame.
    // Unlike the two grouped sections above, these rows sit directly on the
    // page rather than inside a card, so they carry no extra inset.
    final rows = <Widget>[
      for (final a in view.userApps) _InventoryRow(app: a, inset: false),
      if (_showSystem)
        for (final a in view.systemApps)
          _InventoryRow(app: a, system: true, inset: false),
    ];

    return CustomScrollView(
      // Pull-to-refresh has to work even on a device whose report is short
      // enough not to scroll on its own.
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            0,
          ),
          sliver: SliverList(delegate: SliverChildListDelegate(header)),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          sliver: SliverList.separated(
            itemCount: rows.length,
            itemBuilder: (_, i) => rows[i],
            separatorBuilder: (context, _) => Divider(
              height: 1,
              indent: 40 + AppSpacing.sm,
              color: Theme.of(context)
                  .colorScheme
                  .outline
                  .withValues(alpha: 0.12),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          sliver: SliverToBoxAdapter(
            child: view.systemApps.isEmpty
                ? const SizedBox.shrink()
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      label: _showSystem
                          ? l10n.appsSystemHide
                          : l10n.appsSystemShow(view.systemApps.length),
                      leading: _showSystem
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      variant: AppButtonVariant.tertiary,
                      onPressed: () =>
                          setState(() => _showSystem = !_showSystem),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Section sub-heading — one quiet line explaining what a section is, where the
/// rows alone would not say it.
class _Caption extends StatelessWidget {
  const _Caption(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        height: 1.4,
      ),
    );
  }
}

// ── Rows ─────────────────────────────────────────────────────────────────────

/// One trailing state tag: its words are what a screen reader announces, so
/// the row builds them rather than taking finished widgets it cannot read.
@immutable
class _Tag {
  const _Tag(this.label, this.tone);
  final String label;
  final DossierTone tone;
}

/// Shared row skeleton: icon, name, technical line, one or two trailing tags.
class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.packageName,
    required this.label,
    required this.detail,
    required this.tags,
    this.dimmed = false,
    this.inset = true,
  });

  final String? packageName;
  final String label;

  /// Version and package id — the identifying line, in mono.
  final String detail;

  final List<_Tag> tags;

  /// Factory system packages recede: present and readable, never competing
  /// with the apps someone put there on purpose.
  final bool dimmed;

  /// Side padding for rows that sit inside a [DossierGroup] card. Rows laid
  /// directly on the page keep the page's own margin instead.
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // One announcement per row, in reading order — name, identity, state. The
    // children are excluded rather than merged so the mono line isn't read
    // twice and the icon contributes nothing.
    return Semantics(
      container: true,
      label: [
        label,
        detail,
        ...tags.map((t) => t.label),
      ].where((s) => s.isNotEmpty).join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: inset ? AppSpacing.md : 0,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            AppIcon(packageName: packageName, label: label),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: dimmed ? FontWeight.w500 : FontWeight.w600,
                      color: dimmed
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = 0; i < tags.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.xxs),
                    DossierTag(label: tags[i].label, tone: tags[i].tone),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A profile-managed app: how IT deployed it, and whether it actually landed.
class _WorkRow extends StatelessWidget {
  const _WorkRow({required this.app});
  final WorkApp app;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final policy = app.policy;
    final (label, tone) = _installTag(l10n, policy.installType);

    return _AppRow(
      packageName: app.packageName.isEmpty ? null : app.packageName,
      label: app.label,
      detail: [
        if (policy.applicationVersion != null) 'v${policy.applicationVersion}',
        if (app.packageName.isNotEmpty) app.packageName,
      ].join('  ·  '),
      tags: [
        _Tag(label, tone),
        // Only ever stated when the device inventory could answer the
        // question. Unknown stays unsaid.
        if (app.installedLocally == false)
          _Tag(l10n.appsTagNotOnDevice, DossierTone.warning),
      ],
    );
  }

  (String, DossierTone) _installTag(AppLocalizations l10n, String? type) {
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

/// A row from the console inventory.
class _InventoryRow extends StatelessWidget {
  const _InventoryRow({
    required this.app,
    this.system = false,
    this.inset = true,
  });

  final DeviceApplication app;
  final bool system;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (label, tone) = _stateTag(l10n, app);

    return _AppRow(
      packageName: app.packageName,
      label: app.label,
      detail: [
        if (app.versionName != null) 'v${app.versionName}',
        if (app.packageName != null) app.packageName!,
      ].join('  ·  '),
      dimmed: system,
      inset: inset,
      tags: [_Tag(label, tone)],
    );
  }

  (String, DossierTone) _stateTag(AppLocalizations l10n, DeviceApplication app) {
    switch (app.state) {
      case 'INSTALLED':
        return (l10n.appStateInstalled, DossierTone.success);
      case 'REMOVED':
      case 'UNINSTALLED':
        return (l10n.appStateRemoved, DossierTone.danger);
      case null:
        return (l10n.valueUnknown, DossierTone.neutral);
      default:
        return (prettyToken(app.state!), DossierTone.neutral);
    }
  }
}

/// A package the device has but the console has not recorded. Drift, stated
/// plainly — the console's inventory is a snapshot, not live truth.
class _LocalRow extends StatelessWidget {
  const _LocalRow({required this.app});
  final InstalledApp app;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _AppRow(
      packageName: app.packageName,
      label: app.label,
      detail: [
        if (app.versionName != null) 'v${app.versionName}',
        app.packageName,
      ].join('  ·  '),
      dimmed: app.systemApp,
      tags: [
        _Tag(l10n.appsTagNotSynced, DossierTone.warning),
        if (app.systemApp) _Tag(l10n.appsTagSystem, DossierTone.neutral),
      ],
    );
  }
}
