import 'package:meta/meta.dart';

@immutable
class ComplianceCheck {
  const ComplianceCheck({
    required this.id,
    required this.title,
    required this.description,
    required this.passing,
    this.fixActionLabel,
    this.fixActionRoute,
  });

  final String id;
  final String title;
  final String description;
  final bool passing;
  final String? fixActionLabel;
  final String? fixActionRoute;

  bool get hasFixAction => fixActionLabel != null && fixActionRoute != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ComplianceCheck &&
          other.id == id &&
          other.title == title &&
          other.description == description &&
          other.passing == passing &&
          other.fixActionLabel == fixActionLabel &&
          other.fixActionRoute == fixActionRoute);

  @override
  int get hashCode => Object.hash(
        id,
        title,
        description,
        passing,
        fixActionLabel,
        fixActionRoute,
      );
}
