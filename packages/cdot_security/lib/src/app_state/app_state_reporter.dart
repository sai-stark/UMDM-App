import 'package:flutter/services.dart';

import 'keyed_app_state.dart';

/// Dart facade over the Android `KeyedAppStatesReporter`.
///
/// Phase 3 of the handoff (diagram step 11): once the device has minted a
/// hardware-backed DPoP key and an `agent_uuid`, the app publishes the uuid
/// as a keyed app state. The DPC forwards it to the EMM backend via the
/// Pub/Sub `APPLICATION_REPORT` topic, which is what kicks off the 3-minute
/// TTL the server tracks for the handoff window.
class AppStateReporter {
  AppStateReporter({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.cdotb.umdm.security/app_states';

  /// Canonical key the backend expects for the agent uuid handoff. Changing
  /// this is a coordinated server+client change.
  static const String agentUuidKey = 'cdot.agent_uuid';

  final MethodChannel _channel;

  /// Pushes `states` to the DPC.
  ///
  /// When `immediate` is true (default) we call `setStatesImmediate`, which
  /// bypasses JobScheduler batching — required for the handoff path where
  /// the server is waiting on the report inside a 3-minute window. Pass
  /// false for routine telemetry that can ride the next scheduled flush.
  ///
  /// Returns the number of entries the platform actually built and sent.
  Future<int> publishStates(
    List<KeyedAppStateEntry> states, {
    bool immediate = true,
  }) async {
    if (states.isEmpty) {
      throw ArgumentError.value(states, 'states', 'must not be empty');
    }
    final res = await _channel.invokeMethod<int>('publishStates', {
      'states': states.map((s) => s.toMap()).toList(growable: false),
      'immediate': immediate,
    });
    return res ?? 0;
  }

  /// Convenience that posts a single `cdot.agent_uuid = <uuid>` state with
  /// INFO severity. Returns true if the platform reported one entry shipped.
  Future<bool> publishAgentUuid(String agentUuid) async {
    final n = await publishStates([
      KeyedAppStateEntry(
        key: agentUuidKey,
        data: agentUuid,
        message: 'agent_uuid issued by cdot_security',
      ),
    ]);
    return n == 1;
  }
}
