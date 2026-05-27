import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import '../services/network_log_service.dart';

class NetworkLogScreen extends StatelessWidget {
  const NetworkLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final logger = NetworkLogService.instance;
    final theme = Theme.of(context);

    return AppScaffold(
      appBar: AppAppBar(
        title: 'Telemetry Connection Logs',
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              logger.clear();
            },
          ),
        ],
      ),
      body: ValueListenableBuilder<List<NetworkLogEntry>>(
        valueListenable: logger.entries,
        builder: (context, entries, _) {
          if (entries.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.network_ping, size: 48, color: theme.colorScheme.secondary),
                  const SizedBox(height: AppSpacing.sm),
                  Text('No telemetry logs captured yet', style: theme.textTheme.titleMedium),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, i) {
              final e = entries[i];
              Color statusColor = AppColors.success;
              if (e.isError) statusColor = AppColors.danger;
              if (e.isPending) statusColor = Colors.orange;

              return AppCard(
                child: AppListTile(
                  title: '${e.method} · ${e.url}',
                  subtitle: '${e.timestamp.toLocal().toString().split(".")[0]} · '
                      '${e.statusCode != null ? "Status: ${e.statusCode}" : (e.error ?? "Pending")} · '
                      '${e.duration != null ? "${e.duration!.inMilliseconds}ms" : "Attempt: ${e.attempt}"}',
                  leading: Icon(
                    e.isSuccess ? Icons.cloud_done : Icons.cloud_off,
                    color: statusColor,
                  ),
                  onTap: () => _showDetail(context, e),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showDetail(BuildContext context, NetworkLogEntry entry) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text('Connection Log Detail', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  children: [
                    AppListTile(title: 'Method', subtitle: entry.method),
                    AppListTile(title: 'URL', subtitle: entry.url),
                    AppListTile(title: 'Timestamp', subtitle: entry.timestamp.toLocal().toString()),
                    AppListTile(
                      title: 'Status Code',
                      subtitle: entry.statusCode != null ? '${entry.statusCode}' : 'N/A',
                    ),
                    if (entry.error != null)
                      AppListTile(title: 'Error Details', subtitle: entry.error!),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppSectionHeader(label: 'Request Payload Body'),
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    entry.requestBody ?? 'No body',
                    style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
                  ),
                ),
              ),
              if (entry.responseBody != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppSectionHeader(label: 'Response Payload Body'),
                AppCard(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      entry.responseBody!,
                      style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
