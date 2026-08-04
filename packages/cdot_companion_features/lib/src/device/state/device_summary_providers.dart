import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/device_summary.dart';
import '../services/connectivity_service.dart';
import '../services/data_cache_service.dart';
import '../services/payload_service.dart';
import '../services/uemb_api_client.dart';
import 'device_providers.dart';

/// Re-runs the whole console data chain — handshake, device id, and every
/// screen's fetch — in response to an explicit user gesture: the Retry button
/// or pull-to-refresh. Nothing in here fires on its own.
///
/// It starts at [agentHandshakeProvider] rather than at the leaf provider the
/// screen happened to be showing, because that is where the failures a retry is
/// offered for actually come from. [DeviceIdentityException.noSession] and
/// [DeviceIdentityException.noDeviceId] are both raised *upstream* of the leaf,
/// and none of these providers are `autoDispose`, so a failed run keeps its
/// error for the life of the container. Invalidating just the leaf re-awaits
/// that same completed future and re-throws the identical error without a
/// single request leaving the device — the retry looks instant because nothing
/// happened. Invalidating the root cascades down through
/// [resolvedDeviceIdProvider] to the summary, profile and applications
/// providers, so the handoff is genuinely attempted again.
///
/// The fresh-cache short-circuit is bypassed for one read per key too, so a
/// press inside `sync_interval_sec` is not silently answered from storage.
///
/// Both links are invalidated by name rather than relying on the cascade,
/// because the cascade is not always there. [resolvedDeviceIdProvider] only
/// *watches* the handshake on the online branch, and a `ref.watch` that a build
/// never reached creates no dependency. So after a load that started offline
/// there was no edge for an invalidation of the handshake to travel down: the
/// handshake rebuilt, nothing downstream noticed, and Retry left the screen on
/// the identical error even once the network was back. Naming the chain does
/// not depend on which branch the previous build happened to take.
Future<void> retryDeviceData(WidgetRef ref) async {
  // Awaited before the invalidation: the rebuilt providers read the cache almost
  // immediately, so the bypass has to be armed before they start.
  await DataCacheService.instance.bypassFreshOnce();
  ref.invalidate(agentHandshakeProvider);
  ref.invalidate(resolvedDeviceIdProvider);
}

/// The device UUID every UEM console call is keyed on.
///
/// Resolution order:
///   1. `deviceId` returned by `POST /{platform}/device/agent/handoff`
///   2. `device_id` pushed by the DPC via managed config
///   3. the id this device resolved in an earlier session, from storage
///
/// (3) is what makes the offline cache reachable. Sources (1) and (2) both live
/// in memory or in a config the DPC may not push, so after the app is killed
/// there was no id at all, and no id means no `cache::<kind>::<deviceId>` key
/// to read. A cold offline launch therefore failed here, before a single cache
/// lookup, and every screen said "no internet" while a complete copy of the
/// last sync sat unread on disk.
///
/// It is a memory of *this* device's own id, not a guess: it is written only
/// after (1) or (2) resolved it live, and [DataCacheService.clear] drops it on
/// unenroll together with the data it keys. There is still no fourth fallback,
/// because showing another device's data would be worse than showing nothing,
/// so a device that has never once resolved an id throws
/// [DeviceIdentityException.noDeviceId] and the screens render its message.
///
/// The handshake is awaited (not merely read) so the first summary fetch
/// already carries the real id.
final resolvedDeviceIdProvider = FutureProvider<String>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final cache = DataCacheService.instance;

  // An offline handshake can only time out, so skip it rather than making the
  // screen wait on a foregone conclusion. The id may still resolve from a
  // handoff earlier in this session, from managed config, or from storage, and
  // if it does, the cached data below is still servable. Being offline only
  // becomes the error when there is genuinely no id to work with.
  final online = await ConnectivityService.instance.isOnline();
  if (online) {
    try {
      await ref.watch(agentHandshakeProvider.future);
    } catch (e) {
      debugPrint('[DeviceId] handshake failed ($e) — checking managed config.');
    }
  } else {
    debugPrint('[DeviceId] offline — skipping handshake, using known ids.');
  }

  final live = PayloadService.deviceId ?? config.deviceId;
  if (live != null && live.isNotEmpty) {
    // Persisted on every live resolution, not just the first, so a re-enrollment
    // that issues a new id replaces the old one rather than leaving the next
    // offline start pointed at a stale key.
    await cache.rememberDeviceId(live);
    return live;
  }

  final remembered = await cache.lastKnownDeviceId();
  if (remembered != null) {
    debugPrint(
        '[DeviceId] using id remembered from a previous session — cached data is servable.');
    return remembered;
  }

  if (!online) {
    debugPrint(
        '[DeviceId] unresolved, offline, nothing cached — asking the user to connect.');
    throw NetworkUnavailableException.offline;
  }
  debugPrint(
      '[DeviceId] unresolved — no handoff deviceId and no managed config device_id.');
  throw DeviceIdentityException.noDeviceId;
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
  final cache = DataCacheService.instance;
  final cacheKey = 'cache::summary::$deviceId';

  // Serve a fresh cache entry without touching the network.
  final cached = await cache.readFresh(cacheKey, config.syncInterval);
  if (cached != null) {
    debugPrint('[DeviceSummary] cache hit — skipping API call.');
    return DeviceSummary.fromJson(cached);
  }

  try {
    final client = UembApiClient(config);
    final envelope = await client.getDetailedDeviceSummary(deviceId);

    final content = envelope['content'];
    if (content is! List || content.isEmpty) {
      // Not an API fault: on the first launch after enrollment the console
      // routinely answers with an empty page for a device it has accepted but
      // not yet materialised. Thrown as a pending identity error so the screens
      // wait it out instead of accusing the server.
      throw DeviceIdentityException.notListedYet;
    }
    final first = (content.first as Map).cast<String, dynamic>();
    await cache.write(cacheKey, first);
    refreshLastSynced(ref);
    return DeviceSummary.fromJson(first);
  } catch (e) {
    // Offline / server error: fall back to a stale copy if we have one.
    final stale = await cache.readStale(cacheKey);
    if (stale != null) {
      debugPrint('[DeviceSummary] fetch failed ($e) — serving stale cache.');
      return DeviceSummary.fromJson(stale);
    }
    rethrow;
  }
});
