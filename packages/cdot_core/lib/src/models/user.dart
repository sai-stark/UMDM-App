import 'package:meta/meta.dart';

@immutable
class User {
  const User({
    required this.id,
    required this.displayName,
    required this.email,
    this.department,
    this.avatarUrl,
  });

  final String id;
  final String displayName;
  final String email;
  final String? department;
  final String? avatarUrl;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  User copyWith({
    String? id,
    String? displayName,
    String? email,
    String? department,
    String? avatarUrl,
  }) {
    return User(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      department: department ?? this.department,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is User &&
          other.id == id &&
          other.displayName == displayName &&
          other.email == email &&
          other.department == department &&
          other.avatarUrl == avatarUrl);

  @override
  int get hashCode =>
      Object.hash(id, displayName, email, department, avatarUrl);
}
