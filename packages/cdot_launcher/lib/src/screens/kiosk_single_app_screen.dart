import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/launcher_providers.dart';

/// Placeholder UI shown while the system transitions into single-app kiosk
/// mode. Real single-app enforcement is handled by Android Device Policy;
/// this screen exists so the launcher renders something during the handoff.
class KioskSingleAppScreen extends ConsumerWidget {
  const KioskSingleAppScreen({super.key, this.onExit});

  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    final String pkg = ref
            .watch(launcherStateProvider)
            .maybeWhen(
              data: (s) => s.kioskConfig?.singleAppPackageName,
              orElse: () => null,
            ) ??
        l10n.launcherSingleAppFallback;
    return AppScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.launcherSingleAppMode,
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.launcherSingleAppPinnedTo(pkg),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (onExit != null)
                AppButton(
                  label: l10n.launcherAdminExit,
                  variant: AppButtonVariant.secondary,
                  leading: Icons.lock_open,
                  onPressed: onExit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
