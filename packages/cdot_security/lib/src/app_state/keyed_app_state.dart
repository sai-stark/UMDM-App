import 'package:meta/meta.dart';

/// Severity classes accepted by the Android KeyedAppStates API. We expose
/// a Dart enum instead of the AndroidX int constants so callers don't reach
/// into the platform layer; [AppStateReporter] maps these to the underlying
/// values.
enum AppStateSeverity {
  info,
  error;

  /// Wire value sent over the MethodChannel.
  int get wireValue {
    switch (this) {
      case AppStateSeverity.info:
        return 0;
      case AppStateSeverity.error:
        return 1;
    }
  }
}

/// A single entry to push up to the DPC via `KeyedAppStatesReporter`.
///
/// `key` is the slot the DPC stores against (last-write-wins per key). The
/// canonical key used in Phase 3 of the handoff is `cdot.agent_uuid` — see
/// [AppStateReporter.publishAgentUuid].
@immutable
class KeyedAppStateEntry {
  const KeyedAppStateEntry({
    required this.key,
    required this.data,
    this.severity = AppStateSeverity.info,
    this.message,
  });

  final String key;
  final String data;
  final AppStateSeverity severity;
  final String? message;

  Map<String, Object?> toMap() => {
        'key': key,
        'data': data,
        'severity': severity.wireValue,
        if (message != null) 'message': message,
      };

  @override
  bool operator ==(Object other) =>
      other is KeyedAppStateEntry &&
      other.key == key &&
      other.data == data &&
      other.severity == severity &&
      other.message == message;

  @override
  int get hashCode => Object.hash(key, data, severity, message);

  @override
  String toString() =>
      'KeyedAppStateEntry(key:$key, data:$data, severity:${severity.name}'
      '${message == null ? '' : ', message:$message'})';
}
