import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../enums/managed_app_state.dart';

@immutable
class ManagedApp {
  const ManagedApp({
    required this.id,
    required this.packageName,
    required this.name,
    required this.publisher,
    required this.state,
    required this.iconUrl,
    this.shortDescription,
    this.longDescription,
    this.version,
    this.sizeBytes,
    this.permissions = const [],
    this.screenshots = const [],
    this.category,
    this.iconBytes,
  });

  final String id;
  final String packageName;
  final String name;
  final String publisher;
  final ManagedAppState state;
  final String iconUrl;
  final String? shortDescription;
  final String? longDescription;
  final String? version;
  final int? sizeBytes;
  final List<String> permissions;
  final List<String> screenshots;
  final String? category;

  /// Raw PNG bytes of the icon, populated at runtime when the launcher
  /// fetches the real package icon from the OS. Remains null for
  /// catalog/mock entries that only carry an [iconUrl].
  final Uint8List? iconBytes;

  bool get isRequired => state == ManagedAppState.required;
  bool get isInstalled =>
      state == ManagedAppState.installed || state == ManagedAppState.updateAvailable;

  ManagedApp copyWith({ManagedAppState? state, Uint8List? iconBytes}) {
    return ManagedApp(
      id: id,
      packageName: packageName,
      name: name,
      publisher: publisher,
      state: state ?? this.state,
      iconUrl: iconUrl,
      shortDescription: shortDescription,
      longDescription: longDescription,
      version: version,
      sizeBytes: sizeBytes,
      permissions: permissions,
      screenshots: screenshots,
      category: category,
      iconBytes: iconBytes ?? this.iconBytes,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ManagedApp &&
          other.id == id &&
          other.packageName == packageName &&
          other.name == name &&
          other.publisher == publisher &&
          other.state == state &&
          other.iconUrl == iconUrl &&
          other.version == version);

  @override
  int get hashCode =>
      Object.hash(id, packageName, name, publisher, state, iconUrl, version);
}
