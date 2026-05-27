import 'package:flutter/services.dart';
import '../config/app_config.dart';

/// Reads MDM / EMM managed-app configuration from the platform.
///
/// Android: uses the Managed Configurations (App Restrictions) API via a
/// native MethodChannel implemented in MainActivity.kt.
/// iOS: reads com.apple.configuration.managed via the same channel.
///
/// Falls back to [AppConfig.defaults()] if the channel is unreachable or
/// no managed config has been pushed to the device.
class MdmConfigService {
  static const MethodChannel _channel =
      MethodChannel('com.cdot.guard_device_track/mdm_config');

  Future<AppConfig> load() async {
    try {
      final result =
          await _channel.invokeMethod<Map<Object?, Object?>>('getManagedConfig');
      if (result == null || result.isEmpty) {
        return AppConfig.defaults();
      }
      final typedMap = result.map(
        (k, v) => MapEntry(k.toString(), v),
      );
      return AppConfig.fromMdmMap(typedMap);
    } on PlatformException {
      // Channel not implemented on this platform / build → use defaults.
      return AppConfig.defaults();
    } on MissingPluginException {
      return AppConfig.defaults();
    }
  }
}
