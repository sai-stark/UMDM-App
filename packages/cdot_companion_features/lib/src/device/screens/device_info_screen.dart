import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../home/state/home_providers.dart';

class DeviceInfoScreen extends ConsumerWidget {
  const DeviceInfoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deviceAsync = ref.watch(mockCurrentDeviceProvider);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Device info'),
      body: deviceAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: 'Could not load device info',
          message: e.toString(),
          onRetry: () => ref.invalidate(mockCurrentDeviceProvider),
        ),
        data: (d) => _Body(device: d),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.device});
  final Device device;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String enrolledAt = DateFormat.yMMMMd().format(device.enrolledAt);
    return ListView(
      children: [
        const AppSectionHeader(label: 'Device'),
        AppListTile(
          title: 'Model',
          subtitle: '${device.manufacturer} ${device.model}',
          leading: Icon(
            Icons.phone_android,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        AppListTile(
          title: 'Serial number',
          subtitle: device.serialNumber,
          leading: Icon(
            Icons.qr_code_2,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        AppListTile(
          title: 'OS',
          subtitle: device.osVersion,
          leading: Icon(
            Icons.android,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const AppSectionHeader(label: 'Enrollment'),
        AppListTile(
          title: 'Enterprise',
          subtitle: device.enterpriseName,
          leading: Icon(
            Icons.business_outlined,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        AppListTile(
          title: 'Enrolled on',
          subtitle: enrolledAt,
          leading: Icon(
            Icons.calendar_today_outlined,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        AppListTile(
          title: 'Enrolled by',
          subtitle: device.enrolledBy,
          leading: Icon(
            Icons.person_outline,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const AppSectionHeader(label: 'Network'),
        AppListTile(
          title: 'Connection',
          subtitle: device.connectionType ?? 'Not connected',
          leading: Icon(
            Icons.wifi,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        AppListTile(
          title: 'IP address',
          subtitle: device.maskedIpAddress ?? '—',
          leading: Icon(
            Icons.lan_outlined,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const AppSectionHeader(label: 'Storage'),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: _StorageBar(device: device),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _StorageBar extends StatelessWidget {
  const _StorageBar({required this.device});
  final Device device;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double? fraction = device.storageUsedFraction;
    final String label = fraction == null
        ? 'Storage unknown'
        : '${(fraction * 100).round()}% used';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Storage', style: theme.textTheme.titleMedium),
              const Spacer(),
              Text(label, style: theme.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: AppRadii.smallAll,
            child: LinearProgressIndicator(
              minHeight: 8,
              value: fraction,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.brandPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
