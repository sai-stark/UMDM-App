import 'package:flutter/foundation.dart';

/// The employee this device belongs to, as Keycloak holds them
/// (`GET /api/admin/users/{userId}` → `UserRepresentation`).
///
/// Only the identity fields are modelled. The endpoint also returns
/// credentials, realm roles, required actions and group membership; none of
/// that is anything an end user needs to read about themselves on a phone, and
/// parsing it would mean holding a copy of it.
///
/// Every field is nullable because the console is the authority on what it
/// knows: a record with no surname is a record with no surname, and the screen
/// omits the row rather than inventing one.
@immutable
class AccountUser {
  const AccountUser({
    required this.id,
    this.username,
    this.email,
    this.firstName,
    this.lastName,
    this.enabled,
    this.emailVerified,
  });

  factory AccountUser.fromJson(Map<String, dynamic> json) {
    return AccountUser(
      id: json['id'] as String? ?? '',
      username: _text(json['username']),
      email: _text(json['email']),
      firstName: _text(json['firstName']),
      lastName: _text(json['lastName']),
      enabled: json['enabled'] as bool?,
      emailVerified: json['emailVerified'] as bool?,
    );
  }

  final String id;
  final String? username;
  final String? email;
  final String? firstName;
  final String? lastName;

  /// Whether the account may sign in at all. A disabled account is worth
  /// showing: it explains a lock-out the user would otherwise blame on the
  /// device.
  final bool? enabled;

  final bool? emailVerified;

  /// "First Last", falling back through the parts the record actually has.
  ///
  /// Null rather than a placeholder when nothing is known, so callers decide
  /// what an unnamed account looks like on their own screen.
  String? get fullName {
    final parts = [
      if (firstName != null) firstName!,
      if (lastName != null) lastName!,
    ];
    if (parts.isNotEmpty) return parts.join(' ');
    return username ?? email;
  }

  /// Up to two letters for the avatar tile: initials when there is a name, the
  /// first letter of whatever else identifies the account otherwise.
  String? get initials {
    final first = firstName;
    final last = lastName;
    if (first != null && last != null) {
      return '${_initial(first)}${_initial(last)}'.toUpperCase();
    }
    final single = first ?? last ?? username ?? email;
    if (single == null) return null;
    final initial = _initial(single);
    return initial.isEmpty ? null : initial.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (username != null) 'username': username,
        if (email != null) 'email': email,
        if (firstName != null) 'firstName': firstName,
        if (lastName != null) 'lastName': lastName,
        if (enabled != null) 'enabled': enabled,
        if (emailVerified != null) 'emailVerified': emailVerified,
      };
}

/// First character of [value], or the empty string. Guards against a record
/// whose name field is present but blank.
String _initial(String value) => value.isEmpty ? '' : value.substring(0, 1);

/// Trims, and treats a blank string as absent. The console sends `""` for a
/// field an administrator cleared, which is "not known", not a value.
String? _text(Object? raw) {
  if (raw is! String) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}
