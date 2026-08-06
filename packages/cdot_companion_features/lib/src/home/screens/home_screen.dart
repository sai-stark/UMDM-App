import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app_catalog/widgets/app_icon.dart';
import '../../common/device_presentation.dart';
import '../../common/spoof_presentation.dart';
import '../../common/widgets/async_body.dart';
import '../../common/widgets/dossier.dart';
import '../../device/models/device_summary.dart';
import '../../device/services/location_spoof_detector.dart';
import '../../device/state/device_providers.dart';
import '../../device/state/device_summary_providers.dart';
import '../../profile/models/android_profile.dart';
import '../../profile/state/profile_providers.dart';
import '../widgets/briefing.dart';

/// The daily briefing.
///
/// Home deliberately does **not** restate the Device hub. The Device tab is the
/// dossier: what this device *is* (posture reading, RAM/storage/battery
/// instruments, enrollment specs, report links). Home answers the three
/// questions a person actually opens the app with:
///
///   1. *Is anything wrong?* One verdict, count-led when it isn't clean.
///   2. *What do I have to do about it?* A numbered queue of real tasks,
///      derived from non-compliance plus genuinely actionable device state
///      (storage nearly full, battery low, data served from cache).
///   3. *What do I use every day?* The managed apps, and a few shortcuts.
///
/// Device vitals appear here only when they've become a *problem worth acting
/// on*, never as a second copy of the Device tab's instrument strip.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.onSeeAllApps,
    this.onComplianceTap,
    this.onOpenDevice,
    this.onOpenPolicy,
    this.onOpenLocation,
    this.onReportIssue,
  });

  final VoidCallback? onSeeAllApps;
  final VoidCallback? onComplianceTap;
  final VoidCallback? onOpenDevice;
  final VoidCallback? onOpenPolicy;
  final VoidCallback? onOpenLocation;
  final VoidCallback? onReportIssue;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// How many queue items are shown before the section defers to the full
  /// compliance report.
  static const int _maxVisibleActions = 4;

  /// Scroll distance over which [BriefingStickyBar] fades in. Roughly the
  /// height of the masthead, so the bar has fully arrived by the time the
  /// greeting has fully left.
  static const double _stickyTravel = 96;

  final ScrollController _scroll = ScrollController();
  double _stickyProgress = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    if (kDebugMode) {
      _logAppCheckToken();
    }
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final double next =
        (_scroll.offset / _stickyTravel).clamp(0.0, 1.0).toDouble();
    // Only rebuild on a visible step. A setState per scroll frame rebuilds the
    // whole briefing, and the bar cannot show a change finer than this anyway.
    if ((next - _stickyProgress).abs() < 0.02) return;
    setState(() => _stickyProgress = next);
  }

  Future<void> _logAppCheckToken() async {
    try {
      final token = await FirebaseAppCheck.instance.getToken(true);
      debugPrint('AppCheck token: $token');
    } catch (e, st) {
      debugPrint('AppCheck token fetch failed: $e\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final summaryAsync = ref.watch(deviceSummaryProvider);

    final lastSynced = ref.watch(lastSyncedProvider);
    final syncInterval = ref.watch(mdmConfigProvider).value?.syncInterval ??
        const Duration(hours: 1);
    final stale = lastSynced == null ||
        DateTime.now().difference(lastSynced) > syncInterval * 2;

    return AppScaffold(
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () => retryDeviceData(ref),
            // Framed by `AppPageState`, exactly as on every record screen.
            // Home used to push this down by a fifth of the screen height, so
            // the same "no internet" landed in a different place depending on
            // the tab.
            child: AsyncBody<DeviceSummary>(
              value: summaryAsync,
              shape: LoadingShape.briefing,
              fallbackTitle: l10n.homeErrorTitle,
              onRetry: () => retryDeviceData(ref),
              builder: (summary) => _body(context, summary),
            ),
          ),
          // Sits above the scroll rather than in it, so the greeting stays
          // content and the chrome only appears once the greeting is gone.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: BriefingStickyBar(
              title: l10n.navHome,
              progress: _stickyProgress,
              freshness: lastSynced == null
                  ? l10n.homeNotSyncedYet
                  : l10n.homeSyncedAgo(_relative(l10n, lastSynced)),
              stale: stale,
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, DeviceSummary summary) {
    final l10n = context.l10n;
    final window = AppBreakpoints.of(context);
    final gutter = AppBreakpoints.gutter(window);
    final top = MediaQuery.of(context).padding.top;

    // Data freshness: the one fact the dossier screens never surface.
    final lastSynced = ref.watch(lastSyncedProvider);
    final syncInterval = ref.watch(mdmConfigProvider).value?.syncInterval ??
        const Duration(hours: 1);
    final ago = _relative(l10n, lastSynced);
    final stale = lastSynced == null ||
        DateTime.now().difference(lastSynced) > syncInterval * 2;

    final actions = _actions(
      l10n,
      summary,
      stale: stale,
      ago: ago,
      spoof: ref.watch(spoofReportProvider),
      strictSpoof:
          ref.watch(mdmConfigProvider).value?.strictSpoofBlocking ?? false,
    );
    final overflow = actions.length - _maxVisibleActions;

    int step = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );

    final masthead = reveal(
      BriefingMasthead(
        date: DateFormat('EEEE  ·  d MMMM', l10n.localeName)
            .format(DateTime.now()),
        greeting: _greeting(l10n),
        deviceLine: deviceTitle(l10n, summary),
        freshness: lastSynced == null
            ? l10n.homeNotSyncedYet
            : l10n.homeSyncedAgo(ago),
        stale: stale,
      ),
    );

    // Primary column: the verdict and the work it implies.
    final primary = <Widget>[
      reveal(
        AssuranceHero(
          tone: _heroTone(actions),
          count: actions.isEmpty ? null : actions.length,
          title: actions.isEmpty
              ? l10n.homeAllSetTitle
              : l10n.homeNeedsYouTitle(actions.length),
          detail:
              actions.isEmpty ? l10n.homeAllSetDetail : l10n.homeNeedsYouDetail,
          footerLabel: l10n.homeProtectedSince,
          footerValue: summary.enrollmentTime == null
              ? null
              : DateFormat.yMMMd(l10n.localeName)
                  .format(summary.enrollmentTime!),
          onTap: widget.onComplianceTap,
        ),
      ),
      if (actions.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xl),
        reveal(
          SectionRule(
            label: l10n.homeSectionNeedsYou,
            trailing: overflow > 0
                ? _TextAction(
                    label: l10n.homeReviewAll,
                    onTap: widget.onComplianceTap,
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          ActionQueue(
            actions: actions.take(_maxVisibleActions).toList(),
          ),
        ),
      ],
    ];

    // Secondary column: the everyday stuff.
    final secondary = <Widget>[
      reveal(SectionRule(label: l10n.homeSectionShortcuts)),
      const SizedBox(height: AppSpacing.xs),
      reveal(
        ShortcutGrid(
          shortcuts: [
            BriefingShortcut(
              icon: AppIcons.report,
              label: l10n.homeShortcutDevice,
              onTap: widget.onOpenDevice,
            ),
            BriefingShortcut(
              icon: AppIcons.shield,
              label: l10n.homeShortcutPolicy,
              onTap: widget.onOpenPolicy,
            ),
            BriefingShortcut(
              icon: AppIcons.location,
              label: l10n.homeShortcutLocation,
              onTap: widget.onOpenLocation,
            ),
            BriefingShortcut(
              icon: AppIcons.grid,
              label: l10n.navApps,
              onTap: widget.onSeeAllApps,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      reveal(
        SectionRule(
          label: l10n.homeSectionWorkApps,
          trailing:
              _TextAction(label: l10n.homeBrowse, onTap: widget.onSeeAllApps),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      reveal(_WorkApps(window: window)),
    ];

    final padding = EdgeInsets.fromLTRB(
      gutter,
      top + AppSpacing.md,
      gutter,
      AppSpacing.xxl,
    );

    // On a tablet the briefing splits: the verdict and its task queue hold the
    // wider column, the everyday shortcuts and apps sit beside it, instead of
    // one portrait column stretched across the window.
    if (window == AppWindowClass.expanded) {
      return SingleChildScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                masthead,
                const SizedBox(height: AppSpacing.xl),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxl),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: secondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: padding,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.maxContentWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                masthead,
                const SizedBox(height: AppSpacing.lg),
                ...primary,
                const SizedBox(height: AppSpacing.xl),
                ...secondary,
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Briefing content.

  String _greeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l10n.homeGreetingMorning;
    if (hour < 17) return l10n.homeGreetingAfternoon;
    return l10n.homeGreetingEvening;
  }

  /// Relative "4 min ago" label for [at], reusing the Settings vocabulary.
  String _relative(AppLocalizations l10n, DateTime? at) {
    if (at == null) return l10n.homeNotSyncedYet;
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return l10n.lastSyncedJustNow;
    if (diff.inHours < 1) return l10n.lastSyncedMinutes(diff.inMinutes);
    if (diff.inDays < 1) return l10n.lastSyncedHours(diff.inHours);
    return l10n.lastSyncedDays(diff.inDays);
  }

  /// Everything the reader can actually do something about, worst first.
  ///
  /// Device vitals only qualify once they cross a threshold where a person can
  /// act. Otherwise they belong on the Device tab's instrument strip, not here.
  List<BriefingAction> _actions(
    AppLocalizations l10n,
    DeviceSummary summary, {
    required bool stale,
    required String ago,
    SpoofReport? spoof,
    bool strictSpoof = false,
  }) {
    final compliant = summary.policyCompliant ?? true;
    final actions = <BriefingAction>[];

    // The management profile's app catalog carries a friendly name for every
    // pushed work app, installed or not — the on-device installed-apps list
    // doesn't, since a "not installed" issue is by definition missing from it.
    final appNames = <String, String>{
      for (final app
          in ref.watch(deviceProfileProvider).valueOrNull?.applications ??
              const <ApplicationPolicy>[])
        if (app.packageName != null && app.applicationName != null)
          app.packageName!: app.applicationName!,
    };

    // First in the queue: while this holds, the device is not reporting a
    // location at all, which outranks anything else here.
    if (SpoofPresentation.isUserVisible(spoof)) {
      final blocking = spoof!.blocked(strict: strictSpoof);
      actions.add(
        BriefingAction(
          title: blocking
              ? l10n.homeActionSpoofBlockedTitle
              : l10n.homeActionSpoofRiskTitle,
          detail: blocking
              ? l10n.homeActionSpoofBlockedDetail
              : l10n.homeActionSpoofRiskDetail,
          tone: SpoofPresentation.tone(spoof.confidence),
          onTap: widget.onOpenLocation,
        ),
      );
    }

    for (final issue in summary.nonCompliance) {
      // Two "Applications" issues read as an identical, undifferentiated row
      // without the package name — append it so each queue entry names the
      // actual app the reader needs to deal with.
      final reason = issue.nonComplianceReason == null
          ? l10n.homeActionPolicyFallbackDetail
          : prettyToken(issue.nonComplianceReason!);
      final detail = [
        reason,
        if (issue.packageName != null)
          appNames[issue.packageName!] ?? issue.packageName!,
      ].join(' · ');
      actions.add(
        BriefingAction(
          title: issue.settingName == null
              ? l10n.homeActionPolicyFallbackTitle
              : prettyToken(issue.settingName!),
          detail: detail,
          tone: compliant ? DossierTone.warning : DossierTone.danger,
          onTap: widget.onComplianceTap,
        ),
      );
    }

    final storage = summary.memory?.storageUsedFraction;
    if (storage != null && storage > 0.9) {
      actions.add(
        BriefingAction(
          title: l10n.homeActionStorageTitle,
          detail: l10n.homeActionStorageDetail((storage * 100).round()),
          onTap: widget.onOpenDevice,
        ),
      );
    }

    final power = summary.power;
    if (power?.isBatteryLow == true && power?.isCharging != true) {
      actions.add(
        BriefingAction(
          title: l10n.homeActionBatteryTitle,
          detail: l10n.homeActionBatteryDetail(power?.batteryLevel ?? 0),
        ),
      );
    }

    // Last, because it's about the data rather than the device.
    if (stale) {
      actions.add(
        BriefingAction(
          title: l10n.homeActionOfflineTitle,
          detail: l10n.homeActionOfflineDetail(ago),
          tone: DossierTone.neutral,
        ),
      );
    }

    return actions;
  }

  DossierTone _heroTone(List<BriefingAction> actions) {
    if (actions.isEmpty) return DossierTone.success;
    if (actions.any((a) => a.tone == DossierTone.danger)) {
      return DossierTone.danger;
    }
    return DossierTone.warning;
  }
}

// Managed apps.

/// A swipeable rail on a phone; a wrapped grid once there's width to hold one,
/// so wide windows show the whole set instead of hiding it off-screen.
class _WorkApps extends ConsumerWidget {
  const _WorkApps({required this.window});

  final AppWindowClass window;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(deviceProfileProvider);

    return profileAsync.when(
      loading: () => AppLoadingView(
        shape: LoadingShape.rail,
        padding: EdgeInsets.zero,
        semanticsLabel: context.l10n.commonLoading,
      ),
      error: (_, __) => const _AppsUnavailable(),
      data: (profile) {
        final apps = profile.applications;
        if (apps.isEmpty) return const _AppsUnavailable();

        if (window == AppWindowClass.compact) {
          return SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              itemCount: apps.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
              itemBuilder: (_, i) => SizedBox(
                width: 132,
                child: _AppCard(app: apps[i]),
              ),
            ),
          );
        }

        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final app in apps)
              SizedBox(width: 148, height: 132, child: _AppCard(app: app)),
          ],
        );
      },
    );
  }
}

class _AppsUnavailable extends StatelessWidget {
  const _AppsUnavailable();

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
            Icon(
              AppIcons.apps,
              color: theme.colorScheme.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                context.l10n.homeNoManagedApps,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppCard extends StatelessWidget {
  const _AppCard({required this.app});
  final ApplicationPolicy app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = app.applicationName ??
        app.packageName ??
        context.l10n.homeAppFallbackName;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: AppRadii.cardAll,
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.18),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // The handset's own launcher icon. The console never sends
            // artwork, so this is the only honest picture of the app; a
            // package the device doesn't have falls back to a monogram.
            AppIcon(packageName: app.packageName, label: name),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (app.applicationVersion != null)
                  Text(
                    'v${app.applicationVersion}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Small text action on a section rule.

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, this.onTap});
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.smallAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: AppColors.brandPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
