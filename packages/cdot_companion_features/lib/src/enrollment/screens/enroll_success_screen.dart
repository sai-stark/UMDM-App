import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';

class EnrollSuccessScreen extends StatelessWidget {
  const EnrollSuccessScreen({
    super.key,
    required this.onContinue,
    this.summary = const [
      'Device registered with C-DOT',
      'Policy applied',
      'Your work apps are ready to install',
    ],
  });

  final VoidCallback onContinue;
  final List<String> summary;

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
            const Center(
              child: Icon(
                Icons.check_circle,
                size: 72,
                color: AppColors.success,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              "You're all set",
              style: theme.textTheme.displayMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Your device is enrolled and ready to use.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            ...summary.map(
              (line) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(line, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            AppButton(
              label: 'Continue',
              onPressed: onContinue,
              size: AppButtonSize.large,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}
