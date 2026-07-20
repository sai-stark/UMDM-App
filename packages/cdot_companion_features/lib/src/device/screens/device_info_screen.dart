import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../home/state/home_providers.dart';
import '../state/device_providers.dart';

class DeviceInfoScreen extends ConsumerWidget {
  const DeviceInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deviceAsync = ref.watch(mockCurrentDeviceProvider);
    final mdmConfigAsync = ref.watch(mdmConfigProvider);

    return AppScaffold(
      appBar: const AppAppBar(title: 'Device'),
      body: deviceAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: 'Could not load device info',
          message: e.toString(),
          onRetry: () => ref.invalidate(mockCurrentDeviceProvider),
        ),
        data: (d) => _Body(
          device: d,
          debugMode: mdmConfigAsync.value?.debugMode ?? false,
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.device, required this.debugMode});
  final Device device;
  final bool debugMode;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String enrolledAt = DateFormat.yMMMMd().format(device.enrolledAt);
    final double? storageFraction = device.storageUsedFraction;
    final String storageLabel = storageFraction == null
        ? 'Unknown'
        : '${(storageFraction * 100).round()}% used';
    final String storageDetail = device.storageUsedBytes != null &&
            device.storageTotalBytes != null
        ? '${_formatBytes(device.storageUsedBytes!)} / ${_formatBytes(device.storageTotalBytes!)}'
        : '';

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        // ── Hero device card ──────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E1B4B), Color(0xFF312E81)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: AppRadii.largeAll,
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: AppRadii.mediumAll,
                  ),
                  child: const Icon(
                    Icons.smartphone_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${device.manufacturer} ${device.model}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        device.osVersion,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _StatusPill(state: device.complianceState),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Storage bar ───────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.brandPrimary.withValues(alpha: 0.1),
                        borderRadius: AppRadii.smallAll,
                      ),
                      child: const Icon(
                        Icons.storage_rounded,
                        size: 16,
                        color: AppColors.brandPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Storage',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          storageLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandPrimary,
                          ),
                        ),
                        if (storageDetail.isNotEmpty)
                          Text(
                            storageDetail,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: AppRadii.smallAll,
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: storageFraction,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      storageFraction != null && storageFraction > 0.85
                          ? AppColors.danger
                          : AppColors.brandPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Enrollment info ───────────────────────────────────────────
        const AppSectionHeader(label: 'Enrollment'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: _InfoGroup(
            items: [
              _InfoRow(
                icon: Icons.business_rounded,
                label: 'Enterprise',
                value: device.enterpriseName,
              ),
              _InfoRow(
                icon: Icons.calendar_today_rounded,
                label: 'Enrolled on',
                value: enrolledAt,
              ),
              _InfoRow(
                icon: Icons.person_outline_rounded,
                label: 'Enrolled by',
                value: device.enrolledBy,
              ),
              _InfoRow(
                icon: Icons.badge_outlined,
                label: 'Serial',
                value: device.serialNumber,
                monospace: true,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Network ───────────────────────────────────────────────────
        const AppSectionHeader(label: 'Network'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: _InfoGroup(
            items: [
              _InfoRow(
                icon: Icons.wifi_rounded,
                label: 'Connection',
                value: device.connectionType ?? 'Not connected',
              ),
              _InfoRow(
                icon: Icons.lan_outlined,
                label: 'IP address',
                value: device.maskedIpAddress ?? '—',
                monospace: true,
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Geotracking ───────────────────────────────────────────────
        const AppSectionHeader(label: 'Tools'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: _InfoGroup(
            items: [
              _InfoRow(
                icon: Icons.devices_rounded,
                label: 'Device summary',
                value: 'Full hardware, OS and compliance report',
                onTap: () => context.push('/device/info/summary'),
                isNav: true,
              ),
              _InfoRow(
                icon: Icons.shield_outlined,
                label: 'Management profile',
                value: 'Policies, apps and restrictions applied by IT',
                onTap: () => context.push('/device/info/profile'),
                isNav: true,
              ),
              _InfoRow(
                icon: Icons.location_on_outlined,
                label: 'Geotracking',
                value: 'Verify real-time coordinates',
                onTap: () => context.push('/device/info/tracking'),
                isNav: true,
              ),
              if (debugMode) ...[
                _InfoRow(
                  icon: Icons.tune_rounded,
                  label: 'EMM Config',
                  value: 'Inspect corporate restrictions',
                  onTap: () => context.push('/device/info/debug-config'),
                  isNav: true,
                ),
                _InfoRow(
                  icon: Icons.network_ping_rounded,
                  label: 'Network logs',
                  value: 'Raw payloads and connection history',
                  onTap: () => context.push('/device/info/network-logs'),
                  isNav: true,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(0)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
}

// ── Status pill ────────────────────────────────────────────────────────────────

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.state});
  final ComplianceState state;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      ComplianceState.compliant => ('Compliant', const Color(0xFF6EE7B7)),
      ComplianceState.actionRequired => (
          'Action needed',
          const Color(0xFFFBBF24)
        ),
      ComplianceState.nonCompliant => (
          'Not compliant',
          const Color(0xFFF87171)
        ),
      ComplianceState.unknown => ('Unknown', Colors.white54),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: AppRadii.smallAll,
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ── Grouped info card ──────────────────────────────────────────────────────────

class _InfoGroup extends StatelessWidget {
  const _InfoGroup({required this.items});
  final List<_InfoRow> items;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ClipRRect(
      borderRadius: AppRadii.largeAll,
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: AppRadii.largeAll,
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.15),
          ),
        ),
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              items[i],
              if (i < items.length - 1)
                Divider(
                  height: 1,
                  indent: AppSpacing.md + 20 + AppSpacing.sm,
                  endIndent: 0,
                  color: theme.colorScheme.outline.withValues(alpha: 0.1),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.monospace = false,
    this.isNav = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool monospace;
  final bool isNav;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: monospace
                      ? theme.textTheme.bodyMedium?.copyWith(
                          fontFamily: 'monospace',
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w500,
                        )
                      : theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                ),
              ],
            ),
          ),
          if (isNav)
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}
