import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/data_cache_service.dart';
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

/// Fetches the effective management profile applied to this device from the
/// UEM console (`GET /{platform}/devices/{deviceId}/effective-profile`).
///
/// The endpoint is keyed directly on the device id, so the chain is just
/// handoff → deviceId → this call (no profile-id resolution needed).
/// Failures surface to the screen's error view, which offers a retry.
final deviceProfileProvider = FutureProvider<AndroidProfile>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final deviceId = await ref.watch(resolvedDeviceIdProvider.future);
  final cache = DataCacheService.instance;
  final cacheKey = 'cache::profile::$deviceId';

  final cached = await cache.readFresh(cacheKey, config.syncInterval);
  if (cached != null) {
    debugPrint('[DeviceProfile] cache hit — skipping API call.');
    return AndroidProfile.fromJson(cached);
  }

  try {
    final client = UembApiClient(config);
    final json = await client.getEffectiveProfile(deviceId);
    await cache.write(cacheKey, json);
    refreshLastSynced(ref);
    return AndroidProfile.fromJson(json);
  } catch (e) {
    final stale = await cache.readStale(cacheKey);
    if (stale != null) {
      debugPrint('[DeviceProfile] fetch failed ($e) — serving stale cache.');
      return AndroidProfile.fromJson(stale);
    }
    rethrow;
  }
});
