import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/enrollment_payload.dart';

/// Asks Android to create the work profile described by a scanned enrollment
/// QR code, without sending the user through the browser first.
///
/// The app is only the initiator here: the platform runs its own consent and
/// setup flow and hands the enrollment token to Android Device Policy, which
/// does the actual enrolment. Every entry point degrades quietly: a device that
/// cannot take a work profile, a payload without provisioning extras, or a
/// platform with no channel registered all report "not started", so the caller
/// can fall back to the enrollment URL.
class WorkProfileProvisioningService {
  const WorkProfileProvisioningService();

  static const MethodChannel _channel =
      MethodChannel('com.cdot.guard_device_track/work_profile_provisioning');

  /// Whether this device would accept a new managed profile right now.
  Future<bool> isSupported() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on PlatformException catch (e) {
      debugPrint('[Provisioning] isSupported failed: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Starts work profile setup for [payload].
  ///
  /// Returns true once Android's provisioning flow is on screen. False means
  /// the direct path was unavailable and the caller should open
  /// [EnrollmentPayload.enrollmentUrl] instead.
  Future<bool> start(EnrollmentPayload payload) async {
    if (!payload.supportsDirectProvisioning) return false;
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final bool? started = await _channel.invokeMethod<bool>(
        'provision',
        <String, Object?>{'extras': payload.provisioningExtras},
      );
      return started ?? false;
    } on PlatformException catch (e) {
      debugPrint('[Provisioning] provision failed: ${e.code} ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
