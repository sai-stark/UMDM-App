import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/widgets/async_body.dart';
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
/// Only the work section is actionable, because it is the only one where the
/// user has a decision: an app the profile makes available but the handset does
/// not have goes to the store, an installed one opens. The other two sections
/// are inventory — reading them changes nothing.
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

class _AppCatalogScreenState extends ConsumerState<AppCatalogScreen>
    with WidgetsBindingObserver {
  /// System packages are collapsed by default — 200-odd RROs and providers
  /// would bury the apps someone actually recognises. Never removed, though:
  /// the disclosure below puts every one of them a tap away.
  bool _showSystem = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from the store is the one moment this screen is most likely to
  /// be stale: an app the user just installed would otherwise keep reading
  /// "Available" until they thought to pull down. Only the local half is
  /// re-read — the console's inventory syncs on its own schedule and asking it
  /// again here would not know any sooner.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(installedAppsProvider);
    }
  }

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
        child: AsyncBody<AppsView>(
          value: viewAsync,
          fallbackTitle: l10n.appsErrorTitle,
          onRetry: () => retryDeviceData(ref),
          builder: _report,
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
        icon: AppIcons.apps,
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
                          ? AppIcons.collapse
                          : AppIcons.expand,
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

/// Shared row skeleton: a large launcher icon, then three stacked lines —
/// name, package id, version — one or two trailing tags, and, on work rows
/// only, an action affordance.
///
/// The three facts used to share one crowded mono line, which made a wall of
/// rows read as noise. Stacked and separately weighted, the name leads and the
/// two identifiers sit under it at one calm size. Each line is omitted when the
/// backend or the handset didn't supply it — never padded with a placeholder.
class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.packageName,
    required this.label,
    required this.version,
    required this.tags,
    this.dimmed = false,
    this.inset = true,
    this.onTap,
    this.actionIcon,
    this.actionLabel,
  });

  final String? packageName;
  final String label;

  /// Version string as the source reported it, with no leading `v` — the row
  /// adds that. Null when nothing reported one.
  final String? version;

  final List<_Tag> tags;

  /// Factory system packages recede: present and readable, never competing
  /// with the apps someone put there on purpose.
  final bool dimmed;

  /// Side padding for rows that sit inside a [DossierGroup] card. Rows laid
  /// directly on the page keep the page's own margin instead.
  final bool inset;

  /// What tapping the row does, when it does anything. Null leaves the row as
  /// what most of this screen is: a record, not a control.
  final VoidCallback? onTap;

  /// Quiet glyph marking the row as actionable. Never the only signal — the
  /// tag says which state the app is in, and [actionLabel] is what a screen
  /// reader announces.
  final IconData? actionIcon;

  /// The verb, for the semantics announcement. Colour and glyph alone would
  /// leave the action invisible to anyone not looking at it.
  final String? actionLabel;

  /// Longest edge of the launcher tile — big enough that the artwork, not the
  /// text, is what the eye lands on first, and close enough to the height of
  /// the three lines beside it that the row reads as one block.
  static const double _iconSize = 52;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final interactive = onTap != null;
    final muted = theme.colorScheme.onSurfaceVariant;

    // One size for both identifier lines. They are peers — neither the package
    // id nor the version outranks the other, and giving them different weights
    // would invent a hierarchy that isn't there.
    final identifier = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w400,
      color: muted,
    );

    final content = ConstrainedBox(
      // A control has to stay thumb-sized, even on a row whose text is short.
      constraints: BoxConstraints(
        minHeight: interactive ? AppSpacing.minTouchTarget : 0,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: inset ? AppSpacing.md : 0,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            AppIcon(
              packageName: packageName,
              label: label,
              size: _iconSize,
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: dimmed ? FontWeight.w500 : FontWeight.w600,
                      height: 1.2,
                      letterSpacing: -0.2,
                      color: dimmed ? muted : theme.colorScheme.onSurface,
                    ),
                  ),
                  if (packageName != null && packageName!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      packageName!,
                      maxLines: 1,
                      // A package id is a real identifier, so it keeps the mono
                      // face. Truncation is from the tail: the leading segments
                      // are what tell two vendors apart.
                      overflow: TextOverflow.ellipsis,
                      style: identifier?.copyWith(fontFamily: 'monospace'),
                    ),
                  ],
                  if (version != null && version!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      'v${version!}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: identifier?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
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
            if (actionIcon != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(
                actionIcon,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );

    // One announcement per row, in reading order — name, identity, state, and
    // the verb when there is one. The children are excluded rather than merged
    // so the mono line isn't read twice and the icon contributes nothing;
    // excluding them also drops the gesture detector's own tap action, so an
    // actionable row carries [onTap] on this node itself.
    return Semantics(
      container: true,
      button: interactive,
      onTap: onTap,
      label: [
        label,
        if (packageName != null) packageName!,
        if (version != null && version!.isNotEmpty) 'v${version!}',
        ...tags.map((t) => t.label),
        if (interactive && actionLabel != null) actionLabel!,
      ].where((s) => s.isNotEmpty).join(', '),
      excludeSemantics: true,
      child: interactive
          ? SpringScaleTap(onTap: onTap, scaleBound: 0.985, child: content)
          : content,
    );
  }
}

/// A profile-managed app, and the one thing the user can do about it.
///
/// The state tag reads from the handset, not from the policy: an app the
/// profile calls INSTALL_REMOVABLE but that never landed is *Available*, not
/// *Installed*, and tapping it goes to the store. Policy is a second tag only
/// where it adds something the first does not — "Required", for an app the
/// user cannot decline.
class _WorkRow extends ConsumerWidget {
  const _WorkRow({required this.app});
  final WorkApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final policy = app.policy;
    final (stateLabel, stateTone) = _stateTag(l10n);

    final (IconData?, String?) action = app.canInstall
        ? (AppIcons.download, l10n.appsActionInstall)
        : app.canViewInStore
            ? (AppIcons.store, l10n.appsActionView)
            // Blocked by policy, or a platform that cannot say what is
            // installed: a record, with nothing honest to offer.
            : (null, null);

    return _AppRow(
      packageName: app.packageName.isEmpty ? null : app.packageName,
      label: app.label,
      // What is on the handset, when the handset is the one that knows. The
      // policy version is what IT asked for, which is only the truth for an
      // app that hasn't landed yet.
      version: app.local?.versionName ?? policy.applicationVersion,
      tags: [
        _Tag(stateLabel, stateTone),
        // A required app that is missing is the one case worth colouring:
        // everything else here is just how the profile is written. Skipped when
        // the state tag has already fallen back to stating the policy, which
        // would otherwise say "Required" twice.
        if (app.isRequired && app.status != WorkAppStatus.unknown)
          _Tag(
            l10n.installTypeRequired,
            app.status == WorkAppStatus.available
                ? DossierTone.warning
                : DossierTone.info,
          ),
      ],
      actionIcon: action.$1,
      actionLabel: action.$2,
      onTap: action.$1 == null ? null : () => _act(context, ref),
    );
  }

  /// Every tap is the same handoff: show the package in the store, whether it
  /// is already installed or not. An installed app is never launched from here
  /// — the store listing is what this row links to, and this screen only
  /// reports what came back when the handset had nowhere to send the request.
  Future<void> _act(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(installedAppsServiceProvider);

    if (await service.openStore(app.packageName)) return;

    messenger.showSnackBar(
      SnackBar(content: Text(l10n.appsStoreUnavailable)),
    );
  }

  /// What the device says, with policy only breaking the tie it alone can:
  /// BLOCKED is a policy fact no package manager can report.
  (String, DossierTone) _stateTag(AppLocalizations l10n) {
    switch (app.status) {
      case WorkAppStatus.installed:
        return (l10n.appStateInstalled, DossierTone.success);
      case WorkAppStatus.available:
        return (l10n.appStateAvailable, DossierTone.neutral);
      case WorkAppStatus.blocked:
        return (l10n.appStateBlocked, DossierTone.danger);
      case WorkAppStatus.unknown:
        // No package manager to ask. Fall back to stating the policy, which is
        // the only thing actually known, rather than guessing at presence.
        return _policyTag(l10n, app.policy.installType);
    }
  }

  (String, DossierTone) _policyTag(AppLocalizations l10n, String? type) {
    switch (type) {
      case 'FORCE_INSTALLED':
        return (l10n.installTypeRequired, DossierTone.info);
      case 'INSTALL_REMOVABLE':
        return (l10n.installTypeInstalled, DossierTone.success);
      case 'AVAILABLE':
        return (l10n.installTypeAvailable, DossierTone.neutral);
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
      version: app.versionName,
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
      version: app.versionName,
      dimmed: app.systemApp,
      tags: [
        _Tag(l10n.appsTagNotSynced, DossierTone.warning),
        if (app.systemApp) _Tag(l10n.appsTagSystem, DossierTone.neutral),
      ],
    );
  }
}
