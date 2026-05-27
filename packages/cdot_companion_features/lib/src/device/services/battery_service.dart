import 'package:battery_plus/battery_plus.dart';
import '../models/device_payload.dart';

/// Wraps battery_plus to collect level, charging state and health.
/// All calls are guarded; returns [BatteryInfo] with nulls on failure.
class BatteryService {
  final Battery _battery = Battery();

  Future<BatteryInfo> collect() async {
    int? level;
    String? status;
    String? health;

    try {
      level = await _battery.batteryLevel;
    } catch (_) {}

    try {
      final state = await _battery.batteryState;
      status = _stateToString(state);
    } catch (_) {}

    // battery_plus does not expose health directly on all platforms.
    // Android health is accessible only via platform channels.
    health = null;

    return BatteryInfo(level: level, status: status, health: health);
  }

  String _stateToString(BatteryState state) {
    switch (state) {
      case BatteryState.charging:
        return 'charging';
      case BatteryState.discharging:
        return 'discharging';
      case BatteryState.full:
        return 'full';
      default:
        return 'unknown';
    }
  }
}
