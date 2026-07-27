import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/enrollment_providers.dart';

class EnrollMethodScreen extends ConsumerWidget {
  const EnrollMethodScreen({
    super.key,
    required this.onMethodChosen,
    this.onSkip,
  });

  final ValueChanged<EnrollmentType> onMethodChosen;

  /// Debug-only shortcut that marks the device as enrolled without the real
  /// Android Device Policy handoff, so the dashboard can be inspected on a
  /// simulator or unmanaged device. Never shown in release builds.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    final top = MediaQuery.of(context).padding.top;

    return AppScaffold(
      body: Column(
        children: [
          // ── Hero section ──────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              top + AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1E1B4B), Color(0xFF312E81)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Back button
                GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: AppRadii.smallAll,
                    ),
                    child: const Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Icon
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: AppRadii.mediumAll,
                  ),
                  child: const Icon(
                    Icons.phonelink_setup_outlined,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                Text(
                  l10n.enrollTitle,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.enrollSubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),

          // ── Method options ────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                const SizedBox(height: AppSpacing.sm),
                _MethodCard(
                  icon: Icons.qr_code_scanner_rounded,
                  title: l10n.enrollQrTitle,
                  body: l10n.enrollQrBody,
                  badge: l10n.enrollQrBadge,
                  badgeColor: const Color(0xFF6366F1),
                  onTap: () {
                    ref.read(selectedEnrollmentMethodProvider.notifier).state =
                        EnrollmentType.qrCode;
                    onMethodChosen(EnrollmentType.qrCode);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _MethodCard(
                  icon: Icons.link_rounded,
                  title: l10n.enrollUrlOptionTitle,
                  body: l10n.enrollUrlOptionBody,
                  onTap: () {
                    ref.read(selectedEnrollmentMethodProvider.notifier).state =
                        EnrollmentType.enrollmentToken;
                    onMethodChosen(EnrollmentType.enrollmentToken);
                  },
                ),

                // ── Debug-only: bypass the real enrollment handoff ─────────
                if (kDebugMode && onSkip != null) ...[
                  const SizedBox(height: AppSpacing.xl),
                  _SkipEnrollmentButton(onTap: onSkip!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
    this.badge,
    this.badgeColor,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        children: [
          // ── Icon container ───────────────────────────────────────────
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary.withValues(alpha: 0.1),
              borderRadius: AppRadii.mediumAll,
            ),
            child: Icon(icon, color: AppColors.brandPrimary, size: 24),
          ),
          const SizedBox(width: AppSpacing.md),

          // ── Content ──────────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (badgeColor ?? AppColors.brandPrimary)
                              .withValues(alpha: 0.12),
                          borderRadius: AppRadii.smallAll,
                        ),
                        child: Text(
                          badge!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: badgeColor ?? AppColors.brandPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// Dashed, unmistakably "developer" affordance that skips enrollment. Only
/// rendered under [kDebugMode].
class _SkipEnrollmentButton extends StatelessWidget {
  const _SkipEnrollmentButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l10n = context.l10n;
    return Semantics(
      button: true,
      label: l10n.enrollSkipDebugSemantic,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mediumAll,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.06),
            borderRadius: AppRadii.mediumAll,
            border: Border.all(
              color: AppColors.warning.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.bolt_rounded,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  l10n.enrollSkipDebug,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
