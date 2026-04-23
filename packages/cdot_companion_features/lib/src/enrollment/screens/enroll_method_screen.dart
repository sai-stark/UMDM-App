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
    return AppScaffold(
      appBar: const AppAppBar(title: 'Choose how to enroll'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'How would you like to enroll this device?',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _MethodCard(
            icon: Icons.qr_code_scanner,
            title: 'Scan QR code',
            body: 'Point the camera at the QR code provided by IT.',
            onTap: () {
              ref.read(selectedEnrollmentMethodProvider.notifier).state =
                  EnrollmentType.qrCode;
              onMethodChosen(EnrollmentType.qrCode);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _MethodCard(
            icon: Icons.vpn_key_outlined,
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
            icon: Icons.business_outlined,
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
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      semanticLabel: title,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: AppRadii.mediumAll,
            ),
            child: Icon(icon, color: AppColors.brandPrimary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
