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

class _EnrollProgressScreenState extends ConsumerState<EnrollProgressScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final payload = ref.read(enrollmentPayloadProvider);
    await ref.read(enrollProgressProvider.notifier).start(payload: payload);
    if (!mounted) return;
    if (ref.read(enrollProgressProvider).failure == null) {
      widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(enrollProgressProvider);
    final ThemeData theme = Theme.of(context);
    final int totalSteps = EnrollStep.values.length;
    final int doneSteps =
        EnrollStep.values.where((s) => state.isDone(s)).length;

    return AppScaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Back button ─────────────────────────────────────────
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: AppRadii.smallAll,
                    ),
                    child: Icon(
                      Icons.arrow_back,
                      size: 20,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // ── Header ──────────────────────────────────────────────
              Text(
                'Setting up your device',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This usually takes under a minute.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // ── Step tracker ────────────────────────────────────────
              ...List.generate(EnrollStep.values.length, (i) {
                final step = EnrollStep.values[i];
                final bool done = state.isDone(step);
                final bool active =
                    state.currentStep == step && state.failure == null;
                final bool failed =
                    state.failure != null && state.currentStep == step;
                final bool isLast = i == EnrollStep.values.length - 1;

                return _StepItem(
                  label: _labelFor(step),
                  done: done,
                  active: active,
                  failed: failed,
                  showConnector: !isLast,
                  pulseController: _pulseController,
                );
              }),

              const Spacer(),

              // ── Progress bar ─────────────────────────────────────────
              Row(
                children: [
                  Text(
                    'Step $doneSteps of $totalSteps',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${((doneSteps / totalSteps) * 100).round()}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.brandPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadii.smallAll,
                child: LinearProgressIndicator(
                  value: totalSteps == 0 ? 0 : doneSteps / totalSteps,
                  minHeight: 6,
                  backgroundColor:
                      AppColors.brandPrimary.withValues(alpha: 0.12),
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.brandPrimary),
                ),
              ),

              // ── Error state ──────────────────────────────────────────
              if (state.failure != null) ...[
                const SizedBox(height: AppSpacing.lg),
                AppErrorView(
                  title: 'Enrollment failed',
                  message: state.failure!.message,
                  retryLabel: 'Try again',
                  onRetry: () {
                    ref.read(enrollProgressProvider.notifier).reset();
                    _run();
                  },
                ),
              ],

              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }

  String _labelFor(EnrollStep s) {
    return switch (s) {
      EnrollStep.connecting => 'Connecting to server',
      EnrollStep.verifying => 'Verifying device',
      EnrollStep.applying => 'Applying configuration',
      EnrollStep.completing => 'Finalizing setup',
    };
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.label,
    required this.done,
    required this.active,
    required this.failed,
    required this.showConnector,
    required this.pulseController,
  });

  final String label;
  final bool done;
  final bool active;
  final bool failed;
  final bool showConnector;
  final AnimationController pulseController;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final Color dotColor = failed
        ? AppColors.danger
        : done
            ? AppColors.success
            : active
                ? AppColors.brandPrimary
                : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3);

    final Widget dot = Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: dotColor.withValues(alpha: failed || done || active ? 0.15 : 0.08),
        shape: BoxShape.circle,
        border: Border.all(
          color: dotColor,
          width: done ? 0 : 1.5,
        ),
      ),
      child: Center(
        child: failed
            ? Icon(Icons.close_rounded, size: 16, color: AppColors.danger)
            : done
                ? Icon(Icons.check_rounded, size: 16, color: AppColors.success)
                : active
                    ? AnimatedBuilder(
                        animation: pulseController,
                        builder: (_, __) => Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.brandPrimary
                                .withValues(alpha: 0.5 + pulseController.value * 0.5),
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                      ),
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Left: dot + connector line ──────────────────────────────
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              dot,
              if (showConnector)
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: done
                        ? AppColors.success.withValues(alpha: 0.3)
                        : theme.colorScheme.outline.withValues(alpha: 0.2),
                    margin: const EdgeInsets.symmetric(vertical: 2),
                  ),
                ),
            ],
          ),

          const SizedBox(width: AppSpacing.md),

          // ── Right: label ─────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.only(
              top: 6,
              bottom: showConnector ? AppSpacing.lg : 0,
            ),
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: failed
                    ? AppColors.danger
                    : done || active
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                fontWeight:
                    active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
