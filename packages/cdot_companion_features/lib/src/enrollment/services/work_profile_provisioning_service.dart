import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/enrollment_payload.dart';

/// How a work profile provisioning attempt ended.
///
/// Only [provisioned] means a work profile now exists. The rest are distinct
/// because they call for different things: a user who backed out of the
/// platform's consent screen should not be pushed into a browser, whereas a
/// device the direct route could not serve still has the URL route left.
enum WorkProfileProvisioningOutcome {
  /// Android created the work profile and handed the token to the admin.
  provisioned,

  /// The user declined or dismissed the platform's own consent flow.
  cancelled,

  /// Provisioning started but the platform could not complete it.
  failed,

  /// The direct route was never available: no provisioning extras in the QR,
  /// an admin component belonging to another app (Android refuses to let one
  /// app install another as profile owner, which is the usual outcome for an
  /// Android Management API token naming Android Device Policy), a device that
  /// cannot take another managed profile, or a non-Android platform. The
  /// caller should fall back to the enrollment URL.
  unsupported,
}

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

  /// Runs work profile setup for [payload] and waits for it to finish.
  ///
  /// The returned future completes only once Android's own provisioning flow
  /// has closed, so the outcome describes what actually happened rather than
  /// merely that a screen was shown.
  Future<WorkProfileProvisioningOutcome> start(EnrollmentPayload payload) async {
    if (!payload.supportsDirectProvisioning) {
      return WorkProfileProvisioningOutcome.unsupported;
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      return WorkProfileProvisioningOutcome.unsupported;
    }
    try {
      final String? status = await _channel.invokeMethod<String>(
        'provision',
        <String, Object?>{'extras': payload.provisioningExtras},
      );
      return switch (status) {
        'provisioned' => WorkProfileProvisioningOutcome.provisioned,
        'cancelled' => WorkProfileProvisioningOutcome.cancelled,
        'failed' => WorkProfileProvisioningOutcome.failed,
        _ => WorkProfileProvisioningOutcome.unsupported,
      };
    } on PlatformException catch (e) {
      debugPrint('[Provisioning] provision failed: ${e.code} ${e.message}');
      return WorkProfileProvisioningOutcome.failed;
    } on MissingPluginException {
      return WorkProfileProvisioningOutcome.unsupported;
    }
  }
}
