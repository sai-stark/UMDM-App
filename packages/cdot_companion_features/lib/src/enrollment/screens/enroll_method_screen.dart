import 'package:cdot_core/cdot_core.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/enrollment_providers.dart';

class EnrollMethodScreen extends ConsumerWidget {
  const EnrollMethodScreen({super.key, required this.onMethodChosen});

  final ValueChanged<EnrollmentType> onMethodChosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final top = MediaQuery.of(context).padding.top;

    return AppScaffold(
      body: Column(
        children: [
          // ── Hero section ──────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg, top + AppSpacing.lg, AppSpacing.lg, AppSpacing.xl,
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
                  'Enroll your device',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose how you want to connect to your organization.',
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
                  title: 'Scan QR code',
                  body: 'Point the camera at the QR code provided by IT.',
                  badge: 'Recommended',
                  badgeColor: const Color(0xFF6366F1),
                  onTap: () {
                    ref.read(selectedEnrollmentMethodProvider.notifier).state =
                        EnrollmentType.qrCode;
                    onMethodChosen(EnrollmentType.qrCode);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _MethodCard(
                  icon: Icons.vpn_key_rounded,
                  title: 'Enter enrollment token',
                  body: 'Type the 8-character token sent to you by IT.',
                  onTap: () {
                    ref.read(selectedEnrollmentMethodProvider.notifier).state =
                        EnrollmentType.enrollmentToken;
                    onMethodChosen(EnrollmentType.enrollmentToken);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                _MethodCard(
                  icon: Icons.business_rounded,
                  title: 'Sign in with SSO',
                  body: 'Use your organization account to enroll automatically.',
                  onTap: () {
                    ref.read(selectedEnrollmentMethodProvider.notifier).state =
                        EnrollmentType.sso;
                    onMethodChosen(EnrollmentType.sso);
                  },
                ),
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
