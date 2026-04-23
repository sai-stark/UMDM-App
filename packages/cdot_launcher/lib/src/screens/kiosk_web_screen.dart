import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/launcher_providers.dart';

/// Web kiosk shell — the chrome around a whitelisted URL.
///
/// The UI scaffold uses a placeholder instead of a real [WebView] so the
/// launcher package has no native dependency yet. The native integration
/// will swap `_WebViewPlaceholder` for a real `webview_flutter` surface.
class KioskWebScreen extends ConsumerWidget {
  const KioskWebScreen({super.key, this.onExit});

  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final String url = ref
            .watch(launcherStateProvider)
            .maybeWhen(
              data: (s) => s.kioskConfig?.webKioskUrl,
              orElse: () => null,
            ) ??
        'https://example.com/';
    final String org = ref
            .watch(launcherStateProvider)
            .maybeWhen(
              data: (s) => s.organizationName ?? 'Organization',
              orElse: () => 'Organization',
            );
    return AppScaffold(
      appBar: AppAppBar(
        title: org,
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(launcherStateProvider),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          IconButton(
            onPressed: onExit,
            icon: const Icon(Icons.lock_outline),
            tooltip: 'Admin exit',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Row(
              children: [
                const Icon(Icons.lock_outline, size: 14),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    url,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: _WebViewPlaceholder()),
        ],
      ),
    );
  }
}

class _WebViewPlaceholder extends StatelessWidget {
  const _WebViewPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Text(
            'Web kiosk placeholder — the native build will embed a WebView here.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
