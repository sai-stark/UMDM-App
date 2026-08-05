import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../device/services/data_cache_service.dart';
import '../../device/services/uemb_api_client.dart';
import '../../device/state/device_providers.dart';
import '../../device/state/device_summary_providers.dart';
import '../models/account_user.dart';

/// Keycloak id of the employee this device is assigned to.
///
/// Read off the device summary rather than from a login, because this app
/// never signs a person in: it proves the *device's* identity through the DPoP
/// handoff, and the console is what knows whose device it is. Managed config
/// (`user_id`) wins when the DPC pushes one, which is how a deployment that
/// assigns users outside the console still gets a name on the screen.
///
/// Throws [DeviceIdentityException.noUserId] when neither knows. That is not a
/// pending sync: the summary has already loaded by this point, so waiting would
/// not change the answer.
final resolvedUserIdProvider = FutureProvider<String>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);

  final pushed = config.userId;
  if (pushed != null && pushed.isNotEmpty) return pushed;

  final summary = await ref.watch(deviceSummaryProvider.future);
  final fromConsole = summary.userId;
  if (fromConsole != null && fromConsole.isNotEmpty) return fromConsole;

  debugPrint(
    '[Account] no userId on the device summary and none in managed config.',
  );
  throw DeviceIdentityException.noUserId;
});

/// The account record shown in Settings (`GET /api/admin/users/{userId}`).
///
/// Cached and served stale on a failure exactly like the device summary and the
/// profile: a name and an email do not change between one launch and the next,
/// and showing the copy from the last sync beats showing nothing on a train.
final accountUserProvider = FutureProvider<AccountUser>((ref) async {
  final config = await ref.watch(mdmConfigProvider.future);
  if (config.userApiPath.isEmpty) {
    debugPrint('[Account] user endpoint cleared by managed config.');
    throw DeviceIdentityException.noUserEndpoint;
  }

  final userId = await ref.watch(resolvedUserIdProvider.future);
  final cache = DataCacheService.instance;
  final cacheKey = 'cache::account::$userId';

  final cached = await cache.readFresh(cacheKey, config.syncInterval);
  if (cached != null) {
    debugPrint('[Account] cache hit — skipping API call.');
    return AccountUser.fromJson(cached);
  }

  try {
    final json = await UembApiClient(config).getUser(userId);
    await cache.write(cacheKey, json);
    refreshLastSynced(ref);
    return AccountUser.fromJson(json);
  } catch (e) {
    final stale = await cache.readStale(cacheKey);
    if (stale != null) {
      debugPrint('[Account] fetch failed ($e) — serving stale cache.');
      return AccountUser.fromJson(stale);
    }
    rethrow;
  }
});
