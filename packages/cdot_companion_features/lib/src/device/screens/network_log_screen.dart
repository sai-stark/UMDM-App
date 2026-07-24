import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import '../services/network_log_service.dart';

class NetworkLogScreen extends StatefulWidget {
  const NetworkLogScreen({super.key});

  @override
  State<NetworkLogScreen> createState() => _NetworkLogScreenState();
}

class _NetworkLogScreenState extends State<NetworkLogScreen> {
  /// When on (the default), only calls whose URL is an `http://` / `https://`
  /// request are shown — anything else is filtered out.
  bool _httpOnly = true;

  /// True when [entry] is a plain HTTP/HTTPS request.
  bool _isHttp(NetworkLogEntry entry) {
    final url = entry.url.toLowerCase();
    return url.startsWith('http://') || url.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final logger = NetworkLogService.instance;
    final theme = Theme.of(context);

    return AppScaffold(
      appBar: AppAppBar(
        title: 'Telemetry Connection Logs',
        actions: [
          IconButton(
            tooltip: _httpOnly ? 'Showing HTTP/HTTPS only' : 'Showing all logs',
            icon: Icon(_httpOnly ? Icons.filter_alt : Icons.filter_alt_off),
            onPressed: () => setState(() => _httpOnly = !_httpOnly),
          ),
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
        builder: (context, allEntries, _) {
          final entries =
              _httpOnly ? allEntries.where(_isHttp).toList() : allEntries;

          if (entries.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.network_ping,
                    size: 48,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _httpOnly
                        ? 'No HTTP/HTTPS logs captured yet'
                        : 'No telemetry logs captured yet',
                    style: theme.textTheme.titleMedium,
                  ),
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
                  subtitle:
                      '${e.timestamp.toLocal().toString().split(".")[0]} · '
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

  /// Renders the request/response headers map as one `key: value` per line.
  String _formatHeaders(Map<String, String>? headers) {
    if (headers == null || headers.isEmpty) return '—';
    return headers.entries.map((h) => '${h.key}: ${h.value}').join('\n');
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

              // ── REQ ────────────────────────────────────────────────────────
              AppSectionHeader(label: 'REQ'),
              _field(theme, 'Timestamp', entry.timestamp.toLocal().toString()),
              _field(theme, 'URI', entry.url),
              _field(theme, 'HEADER', _formatHeaders(entry.requestHeaders)),
              _field(theme, 'METHOD', entry.method),
              _field(theme, 'PAYLOAD', entry.requestBody ?? 'No body'),

              const SizedBox(height: AppSpacing.md),

              // ── RESPONSE ───────────────────────────────────────────────────
              AppSectionHeader(label: 'RESPONSE'),
              _field(
                theme,
                'Status Code',
                entry.statusCode != null ? '${entry.statusCode}' : 'N/A',
              ),
              _field(theme, 'HEADER', _formatHeaders(entry.responseHeaders)),
              if (entry.error != null)
                _field(theme, 'Error', entry.error!),
              _field(theme, 'PAYLOAD', entry.responseBody ?? 'No body'),
            ],
          ),
        ),
      ),
    );
  }

  /// One labelled monospace block, e.g. `URI` over its value.
  Widget _field(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                value,
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
