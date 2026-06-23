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

  /// Runs the enrollment steps. When [payload] is supplied (e.g. the decoded
  /// text of a scanned QR code) it is validated during the verifying step —
  /// an empty or malformed payload fails enrollment rather than silently
  /// completing.
  Future<void> start({String? payload}) async {
    for (final step in EnrollStep.values) {
      state = state.copyWith(currentStep: step);
      await Future<void>.delayed(const Duration(milliseconds: 800));

      if (step == EnrollStep.verifying && payload != null) {
        if (!_isValidPayload(payload)) {
          state = state.copyWith(
            failure: const EnrollmentFailure(
              step: 'verifying',
              message:
                  'The scanned QR code is not a valid enrollment code. '
                  'Ask IT for a new code and try again.',
            ),
          );
          return;
        }
      }

      state = state.copyWith(
        completed: {...state.completed, step},
      );
    }
  }

  /// A valid enrollment payload is a non-empty enrollment URL or token.
  bool _isValidPayload(String payload) {
    final value = payload.trim();
    if (value.isEmpty) return false;
    final uri = Uri.tryParse(value);
    // Accept either an http(s) enrollment URL or a bare alphanumeric token.
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return uri.host.isNotEmpty;
    }
    return RegExp(r'^[A-Za-z0-9._-]{6,}$').hasMatch(value);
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

/// Raw enrollment payload captured from the source the user chose — the
/// decoded text of a scanned QR code, or the URL/token typed in manually.
/// Consumed by the progress flow to drive the real enrollment handshake.
final enrollmentPayloadProvider = StateProvider<String?>((ref) => null);
