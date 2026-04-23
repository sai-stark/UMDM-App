import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/device_providers.dart';

class ComplianceScreen extends ConsumerWidget {
  const ComplianceScreen({super.key, this.onFixTap});

  final ValueChanged<ComplianceCheck>? onFixTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncChecks = ref.watch(mockComplianceChecksProvider);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Compliance'),
      body: asyncChecks.when(
        loading: () => const AppLoadingView(),
        error: (e, _) => AppErrorView(
          title: 'Could not load compliance',
          message: e.toString(),
          onRetry: () => ref.invalidate(mockComplianceChecksProvider),
        ),
        data: (checks) => _Body(checks: checks, onFixTap: onFixTap),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.checks, this.onFixTap});
  final List<ComplianceCheck> checks;
  final ValueChanged<ComplianceCheck>? onFixTap;

  @override
  Widget build(BuildContext context) {
    final bool allPassing = checks.every((c) => c.passing);
    final int failing = checks.where((c) => !c.passing).length;

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        allPassing ? 'You\'re compliant' : 'Action required',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        allPassing
                            ? 'All policy checks pass.'
                            : '$failing item${failing == 1 ? '' : 's'} need attention.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                AppStatusChip(
                  label: allPassing ? 'Compliant' : 'Action required',
                  tone: allPassing
                      ? AppStatusTone.success
                      : AppStatusTone.warning,
                  icon: allPassing
                      ? Icons.verified_outlined
                      : Icons.warning_amber_outlined,
                ),
              ],
            ),
          ),
        ),
        const AppSectionHeader(label: 'Checks'),
        for (final c in checks)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xxs,
            ),
            child: AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    c.passing ? Icons.check_circle : Icons.error_outline,
                    color: c.passing ? AppColors.success : AppColors.danger,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          c.description,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (!c.passing && c.hasFixAction) ...[
                          const SizedBox(height: AppSpacing.sm),
                          AppButton(
                            label: c.fixActionLabel!,
                            onPressed:
                                onFixTap == null ? null : () => onFixTap!(c),
                            variant: AppButtonVariant.secondary,
                            size: AppButtonSize.small,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}
