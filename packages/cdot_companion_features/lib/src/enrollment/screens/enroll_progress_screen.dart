import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/enrollment_providers.dart';

class EnrollProgressScreen extends ConsumerStatefulWidget {
  const EnrollProgressScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  ConsumerState<EnrollProgressScreen> createState() =>
      _EnrollProgressScreenState();
}

class _EnrollProgressScreenState extends ConsumerState<EnrollProgressScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    await ref.read(enrollProgressProvider.notifier).start();
    if (!mounted) return;
    if (ref.read(enrollProgressProvider).failure == null) {
      widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(enrollProgressProvider);
    final ThemeData theme = Theme.of(context);
    return AppScaffold(
      appBar: const AppAppBar(title: 'Setting up your device'),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.lg),
            for (final step in EnrollStep.values)
              _StepRow(
                label: _labelFor(step),
                done: state.isDone(step),
                active: state.currentStep == step && state.failure == null,
                failed: state.failure != null && state.currentStep == step,
              ),
            const Spacer(),
            if (state.failure != null)
              AppErrorView(
                title: 'Enrollment failed',
                message: state.failure!.message,
                retryLabel: 'Try again',
                onRetry: () {
                  ref.read(enrollProgressProvider.notifier).reset();
                  _run();
                },
              )
            else if (!state.isDone(EnrollStep.completing))
              Text(
                'This usually takes under a minute.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }

  String _labelFor(EnrollStep s) {
    switch (s) {
      case EnrollStep.connecting:
        return 'Connecting to server';
      case EnrollStep.verifying:
        return 'Verifying device';
      case EnrollStep.applying:
        return 'Applying configuration';
      case EnrollStep.completing:
        return 'Finalizing';
    }
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.done,
    required this.active,
    required this.failed,
  });

  final String label;
  final bool done;
  final bool active;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Widget indicator = failed
        ? const Icon(Icons.error_outline, color: AppColors.danger)
        : done
            ? const Icon(Icons.check_circle, color: AppColors.success)
            : active
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.radio_button_unchecked,
                    color: theme.colorScheme.onSurfaceVariant,
                  );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(width: 24, child: Center(child: indicator)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                color: done || active
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
