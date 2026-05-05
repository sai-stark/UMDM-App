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
    final recentMessages = ref.watch(mockMessagesProvider).take(3).toList();
    final ThemeData theme = Theme.of(context);

    return AppScaffold(
      appBar: AppAppBar(
        title: 'Home',
        actions: [
          IconButton(
            icon: AppAvatar(initials: user.initials, size: AppAvatarSize.small),
            onPressed: () {},
            tooltip: user.displayName,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(mockCurrentDeviceProvider),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                'Hello, ${user.displayName.split(' ').first}',
                style: theme.textTheme.headlineMedium,
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: deviceAsync.when(
                data: (d) => _DeviceStatusCard(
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
            const SizedBox(height: AppSpacing.sm),
            const AppSectionHeader(label: 'Quick actions'),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.lock_outline,
                      label: 'Lock device',
                      onTap: widget.onLockDevice,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.sync,
                      label: 'Sync now',
                      onTap: widget.onSyncNow,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.report_gmailerrorred_outlined,
                      label: 'Report issue',
                      onTap: widget.onReportIssue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppSectionHeader(
              label: 'Recent messages',
              actionLabel: recentMessages.isEmpty ? null : 'See all',
              onActionTap: widget.onSeeAllMessages,
            ),
            if (recentMessages.isEmpty)
              const AppEmptyState(
                title: 'No messages yet',
                message: 'Announcements from IT will appear here.',
                icon: Icons.mail_outline,
              )
            else
              for (final m in recentMessages)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xxs,
                  ),
                  child: AppCard(
                    child: Row(
                      children: [
                        if (!m.read)
                          Container(
                            width: 4,
                            height: 36,
                            margin: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
                            color: AppColors.brandPrimary,
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.subject,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                m.sender,
                                style: theme.textTheme.labelMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: AppSpacing.md),
            AppSectionHeader(
              label: 'Featured work apps',
              actionLabel: 'Browse',
              onActionTap: widget.onSeeAllApps,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: _FeaturedAppsRow(),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _DeviceStatusCard extends StatelessWidget {
  const _DeviceStatusCard({required this.device, this.onTap});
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
    final IconData icon = switch (device.complianceState) {
      ComplianceState.compliant => Icons.verified_outlined,
      ComplianceState.actionRequired => Icons.warning_amber_outlined,
      ComplianceState.nonCompliant => Icons.error_outline,
      ComplianceState.unknown => Icons.help_outline,
    };
    final String label = switch (device.complianceState) {
      ComplianceState.compliant => 'Compliant',
      ComplianceState.actionRequired => 'Action required',
      ComplianceState.nonCompliant => 'Not compliant',
      ComplianceState.unknown => 'Unknown',
    };
    return AppCard(
      onTap: onTap,
      semanticLabel: 'Device status: $label',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  device.model,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              AppStatusChip(label: label, tone: tone, icon: icon),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Enrolled with ${device.enterpriseName}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: AppCardPadding.compact,
      child: Column(
        children: [
          Icon(icon, color: AppColors.brandPrimary),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedAppsRow extends StatelessWidget {
  const _FeaturedAppsRow();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    const featured = ['Timesheet', 'Safety', 'Fleet', 'Training'];
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (_, i) {
          return AppCard(
            padding: AppCardPadding.compact,
            child: SizedBox(
              width: 96,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: AppRadii.mediumAll,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      featured[i][0],
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    featured[i],
                    style: theme.textTheme.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemCount: featured.length,
      ),
    );
  }
}
