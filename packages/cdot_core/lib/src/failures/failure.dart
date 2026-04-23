import 'package:meta/meta.dart';

/// Base type for all recoverable errors surfaced to the UI layer.
///
/// Widgets should accept a `Failure` rather than raw `Exception`/`Error`
/// instances. Each subclass carries a stable `code` so localization and
/// analytics can switch on it without string-matching messages.
@immutable
sealed class Failure {
  const Failure({
    required this.code,
    required this.message,
    this.cause,
    this.stackTrace,
  });

  final String code;
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType($code): $message';
}

final class NetworkFailure extends Failure {
  const NetworkFailure({
    required super.message,
    super.cause,
    super.stackTrace,
  }) : super(code: 'network');
}

final class AuthFailure extends Failure {
  const AuthFailure({
    required super.message,
    super.cause,
    super.stackTrace,
  }) : super(code: 'auth');
}

final class EnrollmentFailure extends Failure {
  const EnrollmentFailure({
    required this.step,
    required super.message,
    super.cause,
    super.stackTrace,
  }) : super(code: 'enrollment');

  final String step;
}

final class PolicyFailure extends Failure {
  const PolicyFailure({
    required super.message,
    super.cause,
    super.stackTrace,
  }) : super(code: 'policy');
}

final class UnknownFailure extends Failure {
  const UnknownFailure({
    required super.message,
    super.cause,
    super.stackTrace,
  }) : super(code: 'unknown');
}
