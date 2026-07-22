import 'package:flutter/services.dart';

import 'keyed_app_state.dart';

/// Dart facade over the Android `KeyedAppStatesReporter`.
///
/// Phase 3 of the handoff (diagram step 11): once the device has minted a
/// hardware-backed DPoP key and an `agentId`, the app publishes the id
/// as a keyed app state. The DPC forwards it to the EMM backend via the
/// Pub/Sub `APPLICATION_REPORT` topic, which is what kicks off the 3-minute
/// TTL the server tracks for the handoff window.
class AppStateReporter {
  AppStateReporter({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.cdotb.umdm.security/app_states';

  /// Canonical key the backend expects for the agent id handoff. Changing
  /// this is a coordinated server+client change.
  static const String agentIdKey = 'cdot.agentId';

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

  /// Convenience that posts a single `cdot.agentId = <id>` state with
  /// INFO severity. Returns true if the platform reported one entry shipped.
  Future<bool> publishAgentId(String agentId) async {
    final n = await publishStates([
      KeyedAppStateEntry(
        key: agentIdKey,
        data: agentId,
        message: 'agentId issued by cdot_security',
      ),
    ]);
    return n == 1;
  }
}
