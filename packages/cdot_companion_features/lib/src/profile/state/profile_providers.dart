import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/uemb_api_client.dart';
import '../../device/state/device_providers.dart';
import '../../device/state/device_summary_providers.dart';
import '../models/android_profile.dart';

/// The profile UUID to fetch, taken from the device summary that the handoff's
/// `deviceId` resolved, or from managed config (`profile_id`) when the DPC
/// pushes one.
///
/// There is no sample fallback: an unassigned profile throws
/// [DeviceIdentityException.noProfileId] so the screen says so plainly instead
/// of rendering someone else's policy.
final resolvedProfileIdProvider = FutureProvider<String>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final summary = await ref.watch(deviceSummaryProvider.future);

  final profileId = summary.profileId ?? config.profileId;
  if (profileId == null || profileId.isEmpty) {
    debugPrint('[ProfileId] unresolved — device summary carried no profileId.');
    throw DeviceIdentityException.noProfileId;
  }
  return profileId;
});

/// Fetches the management profile applied to this device from the UEM console
/// (`GET /{platform}/profiles/{id}`).
///
/// The id comes from [resolvedProfileIdProvider], so the chain is
/// handoff → deviceId → device summary → profileId → this call.
/// Failures surface to the screen's error view, which offers a retry.
final deviceProfileProvider = FutureProvider<AndroidProfile>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final profileId = await ref.watch(resolvedProfileIdProvider.future);
  final client = UembApiClient(config);
  final json = await client.getProfile(profileId);
  return AndroidProfile.fromJson(json);
});
