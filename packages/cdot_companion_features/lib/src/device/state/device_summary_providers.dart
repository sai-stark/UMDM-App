import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/device_summary.dart';
import '../services/payload_service.dart';
import '../services/uemb_api_client.dart';
import 'device_providers.dart';

/// The device UUID every UEM console call is keyed on.
///
/// Resolution order:
///   1. `deviceId` returned by `POST /{platform}/device/agent/handoff`
///   2. `device_id` pushed by the DPC via managed config
///
/// There is no third fallback: showing another device's data would be worse
/// than showing nothing, so an unresolved id throws
/// [DeviceIdentityException.noDeviceId] and the screens render its message.
///
/// The handshake is awaited (not merely read) so the first summary fetch
/// already carries the real id.
final resolvedDeviceIdProvider = FutureProvider<String>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);

  try {
    await ref.watch(agentHandshakeProvider.future);
  } catch (e) {
    debugPrint('[DeviceId] handshake failed ($e) — checking managed config.');
  }

  final deviceId = PayloadService.deviceId ?? config.deviceId;
  if (deviceId == null || deviceId.isEmpty) {
    debugPrint('[DeviceId] unresolved — no handoff deviceId and no managed config device_id.');
    throw DeviceIdentityException.noDeviceId;
  }
  return deviceId;
});

/// Fetches the detailed device summary from the UEM console
/// (`GET /{platform}/detailed-device-summary?ids={id}`) and unwraps the first
/// entry of the paged envelope.
///
/// The id comes from [resolvedDeviceIdProvider] — i.e. from the handoff, not
/// from a hardcoded constant. Failures surface to the screen's error view,
/// which offers a retry.
final deviceSummaryProvider = FutureProvider<DeviceSummary>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final deviceId = await ref.watch(resolvedDeviceIdProvider.future);
  final client = UembApiClient(config);
  final envelope = await client.getDetailedDeviceSummary(deviceId);

  final content = envelope['content'];
  if (content is! List || content.isEmpty) {
    throw const UembApiException('No device found for the requested id');
  }
  final first = (content.first as Map).cast<String, dynamic>();
  return DeviceSummary.fromJson(first);
});
