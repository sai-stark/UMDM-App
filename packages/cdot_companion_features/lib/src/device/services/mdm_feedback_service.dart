import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

/// Sends the device's Play Integrity Token to the AMAPI DPC via Keyed App States.
///
/// This enables the backend to correlate the verified app token
/// (which the Flutter app includes in every payload) with the hardware
/// serial number (which AMAPI knows from the device enrollment).
class MdmFeedbackService {
  static const MethodChannel _channel =
      MethodChannel('com.cdot.guard_device_track/mdm_feedback');

  /// Reports the device's Play Integrity Token to the AMAPI DPC.
  ///
  /// Call this once at app startup — the DPC will cache and sync the value.
  /// Safe to call on unmanaged devices; the native channel will simply fail
  /// silently if no DPC is present.
  static Future<void> reportIntegrityToken() async {
    try {
      final String? token = await FirebaseAppCheck.instance.getToken(false);
      if (token == null || token.isEmpty) {
        debugPrint('[MdmFeedback] getToken returned null/empty');
        return;
      }
      debugPrint('[MdmFeedback] reporting token len=${token.length}');
      await _channel.invokeMethod('reportDeviceId', {'token': token});
    } on PlatformException catch (e) {
      debugPrint('[MdmFeedback] PlatformException: ${e.code} ${e.message}');
    } catch (e, st) {
      debugPrint('[MdmFeedback] FAILED: $e\n$st');
    }
  }
}
