/// Represents the managed configuration of a single app on the device.
class AppConfigEntry {
  /// The package name of the target app (e.g. `com.google.android.gm`).
  final String packageName;

  /// Human-readable display name (optional, for UI).
  final String? displayName;

  /// The raw config map as received from the DPC (may contain wildcards).
  final Map<String, dynamic> rawConfig;

  /// The resolved config map after wildcard substitution.
  /// Null until [ManagedConfigResolver.resolve] has been called.
  final Map<String, dynamic>? resolvedConfig;

  const AppConfigEntry({
    required this.packageName,
    this.displayName,
    required this.rawConfig,
    this.resolvedConfig,
  });

  AppConfigEntry copyWith({
    String? packageName,
    String? displayName,
    Map<String, dynamic>? rawConfig,
    Map<String, dynamic>? resolvedConfig,
  }) {
    return AppConfigEntry(
      packageName: packageName ?? this.packageName,
      displayName: displayName ?? this.displayName,
      rawConfig: rawConfig ?? this.rawConfig,
      resolvedConfig: resolvedConfig ?? this.resolvedConfig,
    );
  }

  /// Whether all wildcard tokens have been substituted.
  bool get isResolved => resolvedConfig != null;

  @override
  String toString() =>
      'AppConfigEntry(pkg=$packageName, resolved=$isResolved)';
}

/// User-specific attribute values used to substitute wildcard tokens.
///
/// These come from the UEM backend once the user is enrolled.
/// Fields that the backend hasn't populated yet will be null.
class UserAttributes {
  final String? userEmail;
  final String? userId;
  final String? domain;
  final String? deviceSerial;
  final String? displayName;

  /// Any extra attributes the backend may send in the future.
  final Map<String, String> extra;

  const UserAttributes({
    this.userEmail,
    this.userId,
    this.domain,
    this.deviceSerial,
    this.displayName,
    this.extra = const {},
  });

  factory UserAttributes.fromJson(Map<String, dynamic> json) {
    return UserAttributes(
      userEmail: json['USER_EMAIL'] as String?,
      userId: json['USERID'] as String?,
      domain: json['DOMAIN'] as String?,
      deviceSerial: json['DEVICE_SERIAL'] as String?,
      displayName: json['DISPLAY_NAME'] as String?,
      extra: {
        for (final e in (json).entries)
          if (!const {
            'USER_EMAIL',
            'USERID',
            'DOMAIN',
            'DEVICE_SERIAL',
            'DISPLAY_NAME'
          }.contains(e.key))
            e.key: e.value.toString(),
      },
    );
  }

  /// Converts to a flat token map used by [ManagedConfigResolver].
  Map<String, String> toTokenMap() {
    return {
      if (userEmail != null) '\$USER_EMAIL': userEmail!,
      if (userId != null) '\$USERID': userId!,
      if (domain != null) '\$DOMAIN': domain!,
      if (deviceSerial != null) '\$DEVICE_SERIAL': deviceSerial!,
      if (displayName != null) '\$DISPLAY_NAME': displayName!,
      ...extra.map((k, v) => MapEntry('\$$k', v)),
    };
  }
}
