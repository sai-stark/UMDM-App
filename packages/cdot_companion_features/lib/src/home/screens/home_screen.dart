import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/device_presentation.dart';
import '../../common/widgets/dossier.dart';
import '../../device/models/device_summary.dart';
import '../../device/services/uemb_api_client.dart';
import '../../device/state/device_summary_providers.dart';
import '../../profile/models/android_profile.dart';
import '../../profile/state/profile_providers.dart';

/// The launchpad — driven entirely by the live UEM device summary. A neutral
/// device masthead, real compliance posture, live instrument readings, a
/// "manage" hub, and the managed apps pushed by the profile.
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
  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      _logAppCheckToken();
    }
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

    return AppScaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(deviceSummaryProvider)
            ..invalidate(deviceProfileProvider);
        },
        child: summaryAsync.when(
          loading: () => const AppLoadingView(),
          error: (e, _) => ListView(
            children: [
              SizedBox(height: MediaQuery.of(context).size.height * 0.2),
              AppErrorView(
                title: DeviceIdentityException.titleFor(e, l10n.homeErrorTitle),
                message: e.toString(),
                retryLabel: l10n.actionRetry,
                onRetry: () => ref.invalidate(deviceSummaryProvider),
              ),
            ],
          ),
          data: (summary) => _body(context, summary),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, DeviceSummary summary) {
    final l10n = context.l10n;
    final posture = summaryPosture(l10n, summary);
    final metrics = summaryMetrics(l10n, summary);
    final top = MediaQuery.of(context).padding.top;

    int step = 0;
    Widget reveal(Widget child) => Reveal(
          delay: Duration(milliseconds: 55 * step++),
          child: child,
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        top + AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        reveal(_Header(summary: summary)),
        const SizedBox(height: AppSpacing.lg),
        reveal(
          SpringScaleTap(
            onTap: widget.onComplianceTap,
            child: PostureBanner(
              tone: posture.tone,
              icon: posture.icon,
              title: posture.title,
              detail: posture.detail,
              trailing: widget.onComplianceTap == null
                  ? null
                  : Icon(
                      Icons.chevron_right_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
        ),
        if (metrics.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          reveal(MetricStrip(metrics: metrics)),
        ],

        // ── Manage hub ──────────────────────────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(SectionRule(label: l10n.homeSectionManage)),
        const SizedBox(height: AppSpacing.xs),
        reveal(
          DossierGroup(
            children: [
              DossierNavRow(
                icon: Icons.smartphone_rounded,
                title: l10n.homeDeviceDetailsTitle,
                subtitle: l10n.homeDeviceDetailsSubtitle,
                onTap: widget.onOpenDevice,
              ),
              DossierNavRow(
                icon: Icons.shield_rounded,
                title: l10n.homeSecurityPolicyTitle,
                subtitle: l10n.homeSecurityPolicySubtitle,
                onTap: widget.onOpenPolicy,
              ),
              DossierNavRow(
                icon: Icons.location_on_rounded,
                title: l10n.homeLocationTitle,
                subtitle: l10n.homeLocationSubtitle,
                tone: DossierTone.info,
                onTap: widget.onOpenLocation,
              ),
              DossierNavRow(
                icon: Icons.support_agent_rounded,
                title: l10n.homeReportIssueTitle,
                subtitle: l10n.homeReportIssueSubtitle,
                tone: DossierTone.neutral,
                onTap: widget.onReportIssue,
              ),
            ],
          ),
        ),

        // ── Managed apps (from the profile) ─────────────────────────────
        const SizedBox(height: AppSpacing.xl),
        reveal(
          SectionRule(
            label: l10n.homeSectionWorkApps,
            trailing: _SeeAll(
              label: l10n.homeBrowse,
              onTap: widget.onSeeAllApps,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        reveal(const _WorkApps()),
      ],
    );
  }
}

// ── Device masthead ──────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.summary});
  final DeviceSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final online = (summary.status ?? '').toUpperCase() == 'ONLINE';

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.brandPrimary.withValues(alpha: 0.12),
            borderRadius: AppRadii.mediumAll,
          ),
          child: const Icon(
            Icons.smartphone_rounded,
            color: AppColors.brandPrimary,
            size: 24,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(right: 5),
                    decoration: BoxDecoration(
                      color: online
                          ? AppColors.success
                          : theme.colorScheme.outline,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Text(
                    online ? l10n.homeYourDeviceOnline : l10n.homeYourDevice,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                deviceTitle(l10n, summary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Managed apps row (real profile data, else "not available") ───────────────

class _WorkApps extends ConsumerWidget {
  const _WorkApps();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(deviceProfileProvider);

    return profileAsync.when(
      loading: () => const SizedBox(
        height: 132,
        child: Center(child: AppLoadingView(lineCount: 1)),
      ),
      error: (_, __) => const _AppsUnavailable(),
      data: (profile) {
        final apps = profile.applications;
        if (apps.isEmpty) return const _AppsUnavailable();
        return SizedBox(
          height: 132,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: apps.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (_, i) => _AppCard(app: apps[i]),
          ),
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
              Icons.apps_outlined,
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
    return SizedBox(
      width: 132,
      child: DecoratedBox(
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.brandPrimary.withValues(alpha: 0.1),
                  borderRadius: AppRadii.mediumAll,
                ),
                child: const Icon(
                  Icons.android_rounded,
                  color: AppColors.brandPrimary,
                  size: 21,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.applicationName ??
                        app.packageName ??
                        context.l10n.homeAppFallbackName,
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
      ),
    );
  }
}

// ── Small "see all" action ───────────────────────────────────────────────────

class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.label, this.onTap});
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.smallAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
