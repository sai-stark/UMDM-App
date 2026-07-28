import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/data_cache_service.dart';
import '../services/payload_service.dart';
import '../services/uemb_api_client.dart';
import 'device_providers.dart';
import 'device_summary_providers.dart';

/// Unenrolls this device: `DELETE /{platform}/devices/{deviceId}` against the
/// console, then tears down everything this install is holding.
///
/// Ordering is the whole point. The DELETE goes first and is allowed to throw:
/// clearing the local session before the console has dropped the record would
/// leave a device that still shows as enrolled to the administrator but can no
/// longer authenticate to say otherwise — the worst of both states, and one the
/// user cannot get out of from inside the app. Only a confirmed server-side
/// delete earns the local teardown.
///
/// Throws whatever [UembApiClient] threw, already shaped for
/// [ErrorPresentation] — offline, timeout, `noSession`, or the server's own
/// status. Callers show that and leave the device enrolled.
Future<void> unenrollDevice(WidgetRef ref) async {
  final config = await ref.read(mdmConfigProvider.future);

  // The same id every console call is keyed on, resolved from the handoff.
  // Deliberately not falling back to anything looser: a DELETE aimed at a
  // guessed id would unenroll the wrong device.
  final deviceId = await ref.read(resolvedDeviceIdProvider.future);

  debugPrint('[Unenroll] → DELETE device $deviceId');
  await UembApiClient(config).deleteDevice(deviceId);
  debugPrint('[Unenroll] ✔ console dropped the record — clearing local state.');

  // Tokens first: they are bound to a device record that no longer exists, so
  // every subsequent call would 401 anyway.
  PayloadService.resetSession();
  await DataCacheService.instance.clear();

  // Drops the resolved deviceId and both data providers with it, so nothing
  // left on screen is still keyed to the device we just detached.
  ref.invalidate(agentHandshakeProvider);
}
