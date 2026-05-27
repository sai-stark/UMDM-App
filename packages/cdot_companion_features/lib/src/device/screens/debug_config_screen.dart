import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../services/mdm_config_service.dart';
import '../state/device_providers.dart';

class DebugConfigScreen extends ConsumerStatefulWidget {
  const DebugConfigScreen({super.key});

  @override
  ConsumerState<DebugConfigScreen> createState() => _DebugConfigScreenState();
}

class _DebugConfigScreenState extends ConsumerState<DebugConfigScreen> {
  bool _syncing = false;

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      // Reload provider
      ref.invalidate(mdmConfigProvider);
      final fresh = await ref.read(mdmConfigProvider.future);
      if (!mounted) return;
      _toast('Managed configuration synced: ${fresh.backendUrl}');
    } catch (e) {
      if (!mounted) return;
      _toast('Sync failed: $e');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(mdmConfigProvider);

    return AppScaffold(
      appBar: AppAppBar(
        title: 'EMM Policy Settings',
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: _syncing ? null : _sync,
          ),
        ],
      ),
      body: configAsync.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: 'Sync failed',
          message: e.toString(),
          onRetry: _sync,
        ),
        data: (config) {
          final entries = config.toDebugEntries();
          return RefreshIndicator(
            onRefresh: _sync,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                AppCard(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Icon(
                          config.isUsingDefaults ? Icons.lock_open : Icons.gavel,
                          color: config.isUsingDefaults ? AppColors.brandPrimary : AppColors.success,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            config.isUsingDefaults
                                ? 'Defaults active — no managed EMM config pushed.'
                                : 'Managed configuration enforced by Device Policy Controller.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppSectionHeader(label: 'Configured EMM Policies'),
                AppCard(
                  child: Column(
                    children: [
                      for (int i = 0; i < entries.length; i++)
                        AppListTile(
                          title: entries[i].key,
                          subtitle: entries[i].value,
                          leading: const Icon(Icons.settings_ethernet),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
