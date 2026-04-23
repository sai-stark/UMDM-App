import 'package:meta/meta.dart';

@immutable
class Policy {
  const Policy({
    required this.id,
    required this.name,
    required this.version,
    required this.appliedAt,
    this.description,
  });

  final String id;
  final String name;
  final int version;
  final DateTime appliedAt;
  final String? description;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Policy &&
          other.id == id &&
          other.name == name &&
          other.version == version &&
          other.appliedAt == appliedAt &&
          other.description == description);

  @override
  int get hashCode => Object.hash(id, name, version, appliedAt, description);
}
