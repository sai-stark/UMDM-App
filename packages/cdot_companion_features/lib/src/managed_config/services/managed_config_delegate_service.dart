import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native bridge for reading and writing managed app configurations
/// as a **delegate app** (passing `null` for admin component).
///
/// Requires the DPC to have previously called `setDelegatedScopes` granting
/// `DELEGATION_APP_RESTRICTIONS` to this app's package.
///
/// Channel: `com.cdot.guard_device_track/delegate_config`
/// EventChannel: `com.cdot.guard_device_track/restrictions_changed`
class ManagedConfigDelegateService {
  static const MethodChannel _channel =
      MethodChannel('com.cdot.guard_device_track/delegate_config');

  static const EventChannel _restrictionsChannel =
      EventChannel('com.cdot.guard_device_track/restrictions_changed');

  /// Returns the current managed config bundle for [packageName] as a
  /// flat/nested [Map]. Returns an empty map if no config has been pushed.
  ///
  /// Throws [DelegateNotGrantedException] if the DPC hasn't granted scope yet.
  Future<Map<String, dynamic>> getAppRestrictions(String packageName) async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getAppRestrictions',
        {'packageName': packageName},
      );
      return _castMap(result ?? {});
    } on PlatformException catch (e) {
      if (e.code == 'NOT_DELEGATE') {
        throw DelegateNotGrantedException(e.message ?? e.code);
      }
      debugPrint('[ManagedConfigDelegate] getAppRestrictions error: ${e.message}');
      return {};
    } on MissingPluginException {
      // Not on Android or running on simulator — return empty.
      return {};
    }
  }

  /// Pushes [config] as the new managed configuration for [packageName].
  ///
  /// Returns `true` on success.
  /// Throws [DelegateNotGrantedException] if the DPC hasn't granted scope yet.
  Future<bool> setAppRestrictions(
    String packageName,
    Map<String, dynamic> config,
  ) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'setAppRestrictions',
        {
          'packageName': packageName,
          'config': config,
        },
      );
      return result ?? false;
    } on PlatformException catch (e) {
      if (e.code == 'NOT_DELEGATE') {
        throw DelegateNotGrantedException(e.message ?? e.code);
      }
      debugPrint('[ManagedConfigDelegate] setAppRestrictions error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Stream that emits an event whenever the DPC pushes a new managed
  /// configuration to any app on the device.
  ///
  /// Subscribe to this and react by fetching + resolving the new config.
  Stream<void> get restrictionsChangedStream {
    return _restrictionsChannel
        .receiveBroadcastStream()
        .map((_) => null);
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  Map<String, dynamic> _castMap(Map<Object?, Object?> raw) {
    return raw.map((k, v) {
      final key = k?.toString() ?? '';
      final value = v is Map<Object?, Object?> ? _castMap(v) : v;
      return MapEntry(key, value);
    });
  }
}

/// Thrown when this app has not been granted `DELEGATION_APP_RESTRICTIONS`
/// by the active DPC. The DPC must call `setDelegatedScopes` first.
class DelegateNotGrantedException implements Exception {
  final String message;
  const DelegateNotGrantedException(this.message);

  @override
  String toString() => 'DelegateNotGrantedException: $message';
}
