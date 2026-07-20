import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/device_summary.dart';
import '../services/uemb_api_client.dart';
import 'device_providers.dart';

/// Fetches the detailed device summary from the UEM console
/// (`GET /uemb/android/detailed-device-summary?ids={id}`) and unwraps the first
/// entry of the paged envelope.
///
/// The device UUID and API base URL come from managed config (see [AppConfig]);
/// they fall back to sample defaults until the DPC provisions the real values.
/// Failures surface to the screen's error view, which offers a retry.
final deviceSummaryProvider = FutureProvider<DeviceSummary>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final client = UembApiClient(config);
  final envelope = await client.getDetailedDeviceSummary(config.deviceId);

  final content = envelope['content'];
  if (content is! List || content.isEmpty) {
    throw const UembApiException('No device found for the requested id');
  }
  final first = (content.first as Map).cast<String, dynamic>();
  return DeviceSummary.fromJson(first);
});
