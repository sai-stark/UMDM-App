import 'package:cdot_core/cdot_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One step of the enrollment progress flow.
enum EnrollStep { connecting, verifying, applying, completing }

@immutable
class EnrollProgressState {
  const EnrollProgressState({
    required this.currentStep,
    required this.completed,
    this.failure,
  });

  const EnrollProgressState.initial()
      : currentStep = EnrollStep.connecting,
        completed = const {},
        failure = null;

  final EnrollStep currentStep;
  final Set<EnrollStep> completed;
  final EnrollmentFailure? failure;

  bool isDone(EnrollStep s) => completed.contains(s);

  EnrollProgressState copyWith({
    EnrollStep? currentStep,
    Set<EnrollStep>? completed,
    Object? failure = _sentinel,
  }) {
    return EnrollProgressState(
      currentStep: currentStep ?? this.currentStep,
      completed: completed ?? this.completed,
      failure: identical(failure, _sentinel)
          ? this.failure
          : failure as EnrollmentFailure?,
    );
  }

  static const Object _sentinel = Object();
}

/// Progress notifier with a scripted happy path. Each step takes ~800ms.
/// A feature flag or parameter could later trigger an injected failure to
/// exercise the error-handling path.
class EnrollProgressNotifier extends StateNotifier<EnrollProgressState> {
  EnrollProgressNotifier() : super(const EnrollProgressState.initial());

  Future<void> start() async {
    for (final step in EnrollStep.values) {
      state = state.copyWith(currentStep: step);
      await Future<void>.delayed(const Duration(milliseconds: 800));
      state = state.copyWith(
        completed: {...state.completed, step},
      );
    }
  }

  void reset() => state = const EnrollProgressState.initial();

  void simulateFailure(EnrollStep step) {
    state = state.copyWith(
      currentStep: step,
      failure: EnrollmentFailure(
        step: step.name,
        message: 'Could not complete ${step.name}.',
      ),
    );
  }
}

final enrollProgressProvider =
    StateNotifierProvider<EnrollProgressNotifier, EnrollProgressState>(
  (ref) => EnrollProgressNotifier(),
);

/// Currently selected enrollment method. Drives copy on the success screen.
final selectedEnrollmentMethodProvider =
    StateProvider<EnrollmentType?>((ref) => null);
