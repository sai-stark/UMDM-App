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
    final int passing = checks.where((c) => c.passing).length;
    final int failing = checks.where((c) => !c.passing).length;
    final int total = checks.length;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // ── Summary banner ──────────────────────────────────────────────
        _SummaryBanner(
          allPassing: allPassing,
          passing: passing,
          failing: failing,
          total: total,
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Failing items first ─────────────────────────────────────────
        if (failing > 0) ...[
          const AppSectionHeader(label: 'Needs attention'),
          for (final c in checks.where((c) => !c.passing))
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs,
              ),
              child: _ComplianceCard(
                check: c,
                onFixTap: onFixTap,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // ── Passing items ───────────────────────────────────────────────
        if (passing > 0) ...[
          const AppSectionHeader(label: 'Passing'),
          for (final c in checks.where((c) => c.passing))
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs,
              ),
              child: _ComplianceCard(
                check: c,
                onFixTap: onFixTap,
              ),
            ),
        ],

        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

// ── Summary banner ─────────────────────────────────────────────────────────────

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({
    required this.allPassing,
    required this.passing,
    required this.failing,
    required this.total,
  });

  final bool allPassing;
  final int passing;
  final int failing;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: allPassing
              ? [const Color(0xFF065F46), const Color(0xFF064E3B)]
              : [const Color(0xFF78350F), const Color(0xFF451A03)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Icon + label row ──────────────────────────────────────────
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: AppRadii.mediumAll,
                ),
                child: Icon(
                  allPassing
                      ? Icons.verified_rounded
                      : Icons.warning_rounded,
                  color: allPassing
                      ? const Color(0xFF6EE7B7)
                      : const Color(0xFFFBBF24),
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    allPassing ? "You're compliant" : 'Action required',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    allPassing
                        ? 'All policy checks pass.'
                        : '$failing item${failing == 1 ? '' : 's'} need${failing == 1 ? 's' : ''} attention.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // ── Progress bar ──────────────────────────────────────────────
          ClipRRect(
            borderRadius: AppRadii.smallAll,
            child: LinearProgressIndicator(
              value: total == 0 ? 1.0 : passing / total,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(
                allPassing
                    ? const Color(0xFF6EE7B7)
                    : const Color(0xFFFBBF24),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          // ── Stats row ─────────────────────────────────────────────────
          Text(
            '$passing / $total passed',
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white70,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Compliance check card ──────────────────────────────────────────────────────

class _ComplianceCard extends StatelessWidget {
  const _ComplianceCard({required this.check, this.onFixTap});
  final ComplianceCheck check;
  final ValueChanged<ComplianceCheck>? onFixTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color indicatorColor =
        check.passing ? AppColors.success : AppColors.danger;

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Left accent + icon ───────────────────────────────────────
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: indicatorColor.withValues(alpha: 0.1),
              borderRadius: AppRadii.mediumAll,
            ),
            child: Icon(
              check.passing
                  ? Icons.check_circle_outline
                  : Icons.error_outline,
              color: indicatorColor,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),

          // ── Content ──────────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  check.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  check.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (!check.passing && check.hasFixAction) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: check.fixActionLabel!,
                    onPressed:
                        onFixTap == null ? null : () => onFixTap!(check),
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.small,
                  ),
                ],
              ],
            ),
          ),

          // ── Pass indicator ───────────────────────────────────────────
          if (check.passing)
            Icon(
              Icons.check,
              size: 16,
              color: AppColors.success,
            ),
        ],
      ),
    );
  }
}
