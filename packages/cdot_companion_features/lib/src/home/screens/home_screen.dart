import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../messages/state/messages_providers.dart';
import '../state/home_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.onSeeAllMessages,
    this.onSeeAllApps,
    this.onComplianceTap,
    this.onLockDevice,
    this.onSyncNow,
    this.onReportIssue,
  });

  final VoidCallback? onSeeAllMessages;
  final VoidCallback? onSeeAllApps;
  final VoidCallback? onComplianceTap;
  final VoidCallback? onLockDevice;
  final VoidCallback? onSyncNow;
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
    final user = ref.watch(mockCurrentUserProvider);
    final deviceAsync = ref.watch(mockCurrentDeviceProvider);
    final messages = ref.watch(mockMessagesProvider);
    final recentMessages = messages.take(3).toList();
    final ThemeData theme = Theme.of(context);
    final unreadCount = messages.where((m) => !m.read).length;

    return AppScaffold(
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(mockCurrentDeviceProvider),
        child: CustomScrollView(
          slivers: [
            // ── Hero header ──────────────────────────────────────────
            SliverToBoxAdapter(
              child: _HeroHeader(
                user: user,
                unreadCount: unreadCount,
              ),
            ),

            // ── Device status ────────────────────────────────────────
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, AppSpacing.md, AppSpacing.md, 0,
              ),
              sliver: SliverToBoxAdapter(
                child: deviceAsync.when(
                  data: (d) => _StatusGrid(
                    device: d,
                    onTap: widget.onComplianceTap,
                  ),
                  loading: () => const AppLoadingView(lineCount: 3),
                  error: (e, _) => AppErrorView(
                    title: 'Could not load device status',
                    message: e.toString(),
                    onRetry: () => ref.invalidate(mockCurrentDeviceProvider),
                  ),
                ),
              ),
            ),

            // ── Quick actions ─────────────────────────────────────────
            const SliverToBoxAdapter(
              child: AppSectionHeader(label: 'Quick actions'),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.lock_outline,
                        label: 'Lock',
                        color: const Color(0xFF6366F1),
                        onTap: widget.onLockDevice,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.sync_rounded,
                        label: 'Sync',
                        color: const Color(0xFF10B981),
                        onTap: widget.onSyncNow,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.verified_user_outlined,
                        label: 'Compliance',
                        color: const Color(0xFFF59E0B),
                        onTap: widget.onComplianceTap,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.report_outlined,
                        label: 'Report',
                        color: const Color(0xFFEF4444),
                        onTap: widget.onReportIssue,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Recent messages ────────────────────────────────────────
            SliverToBoxAdapter(
              child: AppSectionHeader(
                label: 'Recent messages',
                actionLabel: recentMessages.isEmpty ? null : 'See all',
                onActionTap: widget.onSeeAllMessages,
              ),
            ),
            if (recentMessages.isEmpty)
              const SliverToBoxAdapter(
                child: AppEmptyState(
                  title: 'No messages yet',
                  message: 'Announcements from IT will appear here.',
                  icon: Icons.mail_outline,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: SliverList.separated(
                  itemCount: recentMessages.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, i) => _MessageCard(
                    message: recentMessages[i],
                    theme: theme,
                  ),
                ),
              ),

            // ── Featured work apps ─────────────────────────────────────
            SliverToBoxAdapter(
              child: AppSectionHeader(
                label: 'Work apps',
                actionLabel: 'Browse all',
                onActionTap: widget.onSeeAllApps,
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              sliver: SliverToBoxAdapter(child: _FeaturedAppsRow()),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
          ],
        ),
      ),
    );
  }
}

// ── Hero header ────────────────────────────────────────────────────────────────

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.user, required this.unreadCount});
  final User user;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final top = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md, top + AppSpacing.md, AppSpacing.md, AppSpacing.lg,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF1E1B4B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Avatar + notification bell
          Row(
            children: [
              AppAvatar(initials: user.initials, size: AppAvatarSize.medium),
              const Spacer(),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: AppRadii.mediumAll,
                    ),
                    child: const Icon(
                      Icons.notifications_outlined,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      top: -3,
                      right: -3,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Greeting
          Text(
            'Hey, ${user.displayName.split(' ').first} 👋',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),

          // Org badge
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: AppRadii.smallAll,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.business_outlined,
                  color: Colors.white70,
                  size: 13,
                ),
                const SizedBox(width: 5),
                Text(
                  user.department ?? 'C-DOT',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: Colors.white70,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Device status grid ─────────────────────────────────────────────────────────

class _StatusGrid extends StatelessWidget {
  const _StatusGrid({required this.device, this.onTap});
  final Device device;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppStatusTone tone = switch (device.complianceState) {
      ComplianceState.compliant => AppStatusTone.success,
      ComplianceState.actionRequired => AppStatusTone.warning,
      ComplianceState.nonCompliant => AppStatusTone.danger,
      ComplianceState.unknown => AppStatusTone.neutral,
    };
    final IconData compIcon = switch (device.complianceState) {
      ComplianceState.compliant => Icons.verified_outlined,
      ComplianceState.actionRequired => Icons.warning_amber_outlined,
      ComplianceState.nonCompliant => Icons.error_outline,
      ComplianceState.unknown => Icons.help_outline,
    };
    final String compLabel = switch (device.complianceState) {
      ComplianceState.compliant => 'Compliant',
      ComplianceState.actionRequired => 'Action required',
      ComplianceState.nonCompliant => 'Not compliant',
      ComplianceState.unknown => 'Unknown',
    };
    final Color compColor = switch (tone) {
      AppStatusTone.success => AppColors.success,
      AppStatusTone.warning => AppColors.warning,
      AppStatusTone.danger => AppColors.danger,
      _ => theme.colorScheme.onSurfaceVariant,
    };

    return AppCard(
      onTap: onTap,
      semanticLabel: 'Device status: $compLabel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.brandPrimary.withValues(alpha: 0.1),
                  borderRadius: AppRadii.mediumAll,
                ),
                child: Icon(
                  Icons.smartphone_outlined,
                  color: AppColors.brandPrimary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.model,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      device.enterpriseName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              AppStatusChip(label: compLabel, tone: tone, icon: compIcon),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _StatCell(
                label: 'Status',
                value: compLabel,
                valueColor: compColor,
              ),
              _VertDivider(),
              const _StatCell(
                label: 'Platform',
                value: 'Android 14',
              ),
              _VertDivider(),
              const _StatCell(
                label: 'Last sync',
                value: '2 min ago',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value, this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: valueColor ?? theme.colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _VertDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
    );
  }
}

// ── Quick action tile ──────────────────────────────────────────────────────────

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: AppCardPadding.compact,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: AppRadii.mediumAll,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Message card ───────────────────────────────────────────────────────────────

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, required this.theme});
  final Message message;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 5, right: AppSpacing.sm),
            decoration: BoxDecoration(
              color: message.read ? Colors.transparent : AppColors.brandPrimary,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        message.subject,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: message.read
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: Colors.grey,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  message.sender,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Featured apps ──────────────────────────────────────────────────────────────

class _AppIconPlaceholder extends StatelessWidget {
  const _AppIconPlaceholder({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = switch (name.toLowerCase()) {
      final s when s.contains('time') => [
          const Color(0xFF6366F1),
          const Color(0xFF4F46E5),
        ],
      final s when s.contains('safe') => [
          const Color(0xFF10B981),
          const Color(0xFF059669),
        ],
      final s when s.contains('fleet') => [
          const Color(0xFFF59E0B),
          const Color(0xFFD97706),
        ],
      _ => [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)],
    };
    final IconData icon = switch (name.toLowerCase()) {
      final s when s.contains('time') => Icons.today_outlined,
      final s when s.contains('safe') => Icons.shield_outlined,
      final s when s.contains('fleet') => Icons.local_shipping_outlined,
      _ => Icons.widgets_outlined,
    };
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadii.mediumAll,
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}

class _FeaturedAppsRow extends StatelessWidget {
  const _FeaturedAppsRow();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    const featured = [
      ('Timesheet', 'Track hours'),
      ('Safety', 'Checklists'),
      ('Fleet', 'Vehicle ops'),
      ('Training', 'Learn'),
    ];

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: featured.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, i) {
          final (name, subtitle) = featured[i];
          return AppCard(
            padding: AppCardPadding.compact,
            child: SizedBox(
              width: 100,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _AppIconPlaceholder(name: name),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      name,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
