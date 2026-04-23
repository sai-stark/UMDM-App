import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    required this.onSignIn,
    this.onPrivacyPolicy,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onSignIn;
  final VoidCallback? onPrivacyPolicy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppScaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            const _BrandMark(),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Welcome to CDOT UMDM',
              style: theme.textTheme.displayMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Your device\'s companion for staying connected, compliant, and productive at work.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const Spacer(),
            AppButton(
              label: 'Get started',
              onPressed: onGetStarted,
              size: AppButtonSize.large,
              expand: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Already enrolled? Sign in',
              onPressed: onSignIn,
              variant: AppButtonVariant.tertiary,
              expand: true,
            ),
            if (onPrivacyPolicy != null) ...[
              const SizedBox(height: AppSpacing.md),
              Center(
                child: TextButton(
                  onPressed: onPrivacyPolicy,
                  child: Text(
                    'Privacy policy',
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'CDOT logo',
      child: Container(
        width: 96,
        height: 96,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.brandPrimary,
          borderRadius: AppRadii.modalAll,
        ),
        child: Text(
          'C',
          style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: AppColors.brandOnPrimary,
                fontSize: 48,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}
