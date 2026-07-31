import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/installed_app.dart';

/// Reads the device's own package inventory and launcher icons over the
/// `installed_apps` MethodChannel (see `InstalledAppsChannel.kt`).
///
/// Only Android implements the channel. Anywhere else — desktop, tests, an iOS
/// build — every call resolves to an empty answer rather than throwing, so the
/// apps screen degrades to the console inventory with monogram tiles instead of
/// showing an error for a capability the platform simply doesn't have.
class InstalledAppsService {
  InstalledAppsService({@visibleForTesting MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'com.cdot.guard_device_track/installed_apps';

  final MethodChannel _channel;

  /// Icons already fetched this session, keyed by package name. A null value is
  /// a remembered miss (package not installed here), so a row that falls back
  /// to a monogram never asks the platform twice.
  final Map<String, Uint8List?> _iconCache = <String, Uint8List?>{};

  /// In-flight icon requests, so a rebuild storm cannot fan out duplicate calls
  /// for the same package.
  final Map<String, Future<Uint8List?>> _pending = <String, Future<Uint8List?>>{};

  /// Every package installed on this device. Empty when the platform has no
  /// implementation or the query failed.
  Future<List<InstalledApp>> listApps() async {
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('listApps');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(InstalledApp.fromChannel)
          .where((a) => a.packageName.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException catch (e) {
      debugPrint('[InstalledApps] listApps failed: ${e.message}');
      return const [];
    }
  }

  /// The launcher icon for [packageName] as PNG bytes, or null when the package
  /// isn't installed here. Cached for the lifetime of the service.
  Future<Uint8List?> icon(String packageName) {
    if (_iconCache.containsKey(packageName)) {
      return Future<Uint8List?>.value(_iconCache[packageName]);
    }
    return _pending.putIfAbsent(packageName, () async {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>(
          'getIcon',
          {'packageName': packageName},
        );
        _iconCache[packageName] = bytes;
        return bytes;
      } on MissingPluginException {
        _iconCache[packageName] = null;
        return null;
      } on PlatformException catch (e) {
        debugPrint('[InstalledApps] icon($packageName) failed: ${e.message}');
        _iconCache[packageName] = null;
        return null;
      } finally {
        // removeWhere rather than remove: the entry's value is itself a
        // Future nobody is waiting on, and discarding it would read as a
        // dropped await.
        _pending.removeWhere((key, _) => key == packageName);
      }
    });
  }

  /// Shows [packageName] in whichever store can install it — managed Google
  /// Play first, then any other `market://` handler, then the web listing.
  ///
  /// Installation itself is never this app's job: it hands the package over and
  /// the store takes it from there. False when the handset has no store at all,
  /// or on a platform without the channel, so the caller can say so rather than
  /// leave a tap that appears to do nothing.
  Future<bool> openStore(String packageName) async {
    try {
      final target = await _channel.invokeMethod<String>(
        'openStore',
        {'packageName': packageName},
      );
      debugPrint('[InstalledApps] openStore($packageName) → ${target ?? 'none'}');
      return target != null;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('[InstalledApps] openStore($packageName) failed: ${e.message}');
      return false;
    }
  }

  /// Opens an installed app. False when the package has no launcher activity,
  /// which is a real answer for a background agent, not an error.
  Future<bool> launchApp(String packageName) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'launchApp',
        {'packageName': packageName},
      );
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('[InstalledApps] launchApp($packageName) failed: ${e.message}');
      return false;
    }
  }

  /// The icon for [packageName] if it has already been fetched, so a row can
  /// paint it on first frame with no flicker.
  Uint8List? cachedIcon(String packageName) => _iconCache[packageName];

  /// True once [packageName] has been looked up, hit or miss.
  bool isResolved(String packageName) => _iconCache.containsKey(packageName);
}
