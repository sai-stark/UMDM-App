import 'package:flutter/services.dart';
import '../config/app_config.dart';

/// Native provisioning state of the device, reported by the platform's
/// `DevicePolicyManager`. Used to detect "already enrolled" (case 1)
/// independently of whether managed-config credentials have arrived yet.
class WorkProfileStatus {
  const WorkProfileStatus({
    required this.profileOwner,
    required this.deviceOwner,
  });

  /// No DPC management detected (e.g. installed from Play Store, not enrolled).
  const WorkProfileStatus.none()
      : profileOwner = false,
        deviceOwner = false;

  /// True when a DPC owns the (work) profile this app runs in.
  final bool profileOwner;

  /// True when a DPC owns the whole device (fully-managed).
  final bool deviceOwner;

  /// True when the app is running under any DPC management.
  bool get isManaged => profileOwner || deviceOwner;
}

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

  /// Asks the platform whether this app is running inside a DPC-managed work
  /// profile (or on a fully-managed device). Falls back to
  /// [WorkProfileStatus.none] when the channel is unavailable (e.g. iOS, or a
  /// build without the native handler).
  Future<WorkProfileStatus> getProvisioningState() async {
    try {
      final result = await _channel
          .invokeMethod<Map<Object?, Object?>>('getProvisioningState');
      if (result == null) return const WorkProfileStatus.none();
      return WorkProfileStatus(
        profileOwner: result['profileOwner'] == true,
        deviceOwner: result['deviceOwner'] == true,
      );
    } on PlatformException {
      return const WorkProfileStatus.none();
    } on MissingPluginException {
      return const WorkProfileStatus.none();
    }
  }
}
