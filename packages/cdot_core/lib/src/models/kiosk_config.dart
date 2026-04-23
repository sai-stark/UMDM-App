import 'package:meta/meta.dart';

import '../enums/device_mode.dart';

@immutable
class KioskConfig {
  const KioskConfig({
    required this.mode,
    required this.allowedPackageNames,
    this.singleAppPackageName,
    this.webKioskUrl,
    this.allowedHoursStart,
    this.allowedHoursEnd,
    this.exitPasscodeHash,
    this.wallpaperAssetPath,
    this.organizationName,
    this.organizationLogoAssetPath,
  });

  final DeviceMode mode;
  final List<String> allowedPackageNames;
  final String? singleAppPackageName;
  final String? webKioskUrl;

  /// Minutes from midnight (0–1439) for the start of allowed device hours.
  final int? allowedHoursStart;
  final int? allowedHoursEnd;

  final String? exitPasscodeHash;
  final String? wallpaperAssetPath;
  final String? organizationName;
  final String? organizationLogoAssetPath;

  bool get hasTimeWindow =>
      allowedHoursStart != null && allowedHoursEnd != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KioskConfig &&
          other.mode == mode &&
          _listEq(other.allowedPackageNames, allowedPackageNames) &&
          other.singleAppPackageName == singleAppPackageName &&
          other.webKioskUrl == webKioskUrl &&
          other.allowedHoursStart == allowedHoursStart &&
          other.allowedHoursEnd == allowedHoursEnd &&
          other.exitPasscodeHash == exitPasscodeHash &&
          other.wallpaperAssetPath == wallpaperAssetPath &&
          other.organizationName == organizationName &&
          other.organizationLogoAssetPath == organizationLogoAssetPath);

  @override
  int get hashCode => Object.hashAll([
        mode,
        Object.hashAll(allowedPackageNames),
        singleAppPackageName,
        webKioskUrl,
        allowedHoursStart,
        allowedHoursEnd,
        exitPasscodeHash,
        wallpaperAssetPath,
        organizationName,
        organizationLogoAssetPath,
      ]);

  static bool _listEq<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
