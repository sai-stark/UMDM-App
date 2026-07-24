import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/data_cache_service.dart';
import '../../device/services/uemb_api_client.dart';
import '../../device/state/device_providers.dart';
import '../../device/state/device_summary_providers.dart';
import '../models/device_application.dart';

/// How many applications to request per page. The backend pages this endpoint,
/// so the provider walks every page until [_maxPages] to build the full list.
const int _pageSize = 50;

/// Safety cap on how many pages to walk, so a runaway `totalPages` can never
/// spin the app into an unbounded request loop.
const int _maxPages = 40;

/// Fetches the full list of applications installed on this device from the UEM
/// console (`GET /{platform}/devices/{deviceId}/applications`).
///
/// The endpoint is keyed on the device id, so the chain is
/// handoff → deviceId → this call. The response is paged
/// (`{page: {...}, content: [...]}`); every page is walked and its `content`
/// concatenated. Failures surface to the screen's error view, which offers a
/// retry.
final deviceApplicationsProvider =
    FutureProvider<List<DeviceApplication>>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  final deviceId = await ref.watch(resolvedDeviceIdProvider.future);
  final cache = DataCacheService.instance;
  final cacheKey = 'cache::apps::$deviceId';

  // Serve a fresh cache entry without walking the pages again.
  final cached = await cache.readFresh(cacheKey, config.syncInterval);
  if (cached != null) {
    debugPrint('[DeviceApps] cache hit — skipping API calls.');
    return _appsFrom(cached);
  }

  try {
    final client = UembApiClient(config);

    // Keep the raw page maps so the aggregated list can be cached verbatim.
    final raw = <Map<String, dynamic>>[];
    var pageNumber = 0;
    var totalPages = 1;

    while (pageNumber < totalPages && pageNumber < _maxPages) {
      final envelope = await client.getDeviceApplications(
        deviceId,
        pageNumber: pageNumber,
        pageSize: _pageSize,
      );

      final content = envelope['content'];
      if (content is List) {
        raw.addAll(
          content
              .whereType<Map<String, dynamic>>()
              .map((e) => e.cast<String, dynamic>()),
        );
      }

      // Learn the real page count from the first response; default to a single
      // page when the envelope carries no `page` metadata.
      final page = envelope['page'];
      if (page is Map) {
        totalPages = (page['totalPages'] as num?)?.toInt() ?? totalPages;
      } else if (pageNumber == 0) {
        break;
      }

      pageNumber++;
    }

    await cache.write(cacheKey, {'items': raw});
    refreshLastSynced(ref);
    debugPrint('[DeviceApps] Loaded ${raw.length} applications across '
        '$pageNumber page(s).');
    return raw.map(DeviceApplication.fromJson).toList();
  } catch (e) {
    final stale = await cache.readStale(cacheKey);
    if (stale != null) {
      debugPrint('[DeviceApps] fetch failed ($e) — serving stale cache.');
      return _appsFrom(stale);
    }
    rethrow;
  }
});

/// Rebuilds the app list from a cached `{items: [...]}` envelope.
List<DeviceApplication> _appsFrom(Map<String, dynamic> cached) {
  final items = cached['items'];
  if (items is! List) return const [];
  return items
      .whereType<Map<String, dynamic>>()
      .map((e) => DeviceApplication.fromJson(e.cast<String, dynamic>()))
      .toList();
}
