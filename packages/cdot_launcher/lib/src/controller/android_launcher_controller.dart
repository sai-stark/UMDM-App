import 'dart:async';

import 'package:cdot_core/cdot_core.dart';
import 'package:flutter/services.dart';

import 'launcher_controller.dart';

/// [LauncherController] backed by the Android host via a [MethodChannel].
///
/// Polls `getBatteryPercent` / `getWifiConnected` on a 20-second tick and
/// refreshes the installed-app list on construction + explicit [refresh].
class AndroidLauncherController implements LauncherController {
  AndroidLauncherController({
    MethodChannel? channel,
    Duration statusPollInterval = const Duration(seconds: 20),
    String organizationName = 'C-DOT',
    String exitPasscode = '12345678',
  })  : _channel = channel ?? const MethodChannel(_channelName),
        _pollInterval = statusPollInterval,
        _passcode = exitPasscode,
        _state = LauncherState(
          mode: DeviceMode.kioskMulti,
          apps: const [],
          kioskConfig: const KioskConfig(
            mode: DeviceMode.kioskMulti,
            allowedPackageNames: [],
            organizationName: 'C-DOT',
          ),
          organizationName: organizationName,
        ) {
    _channel.setMethodCallHandler(_methodCallHandler);
    unawaited(_bootstrap());
  }

  static const _channelName = 'cdot.launcher/platform';

  final MethodChannel _channel;
  final Duration _pollInterval;
  final String _passcode;

  final StreamController<LauncherState> _controller =
      StreamController<LauncherState>.broadcast();

  final StreamController<String> _ssoAuthRequestsController =
      StreamController<String>.broadcast();

  LauncherState _state;
  Timer? _pollTimer;
  bool _disposed = false;

  @override
  LauncherState get state => _state;

  @override
  Stream<String> get ssoAuthRequests => _ssoAuthRequestsController.stream;

  @override
  Stream<LauncherState> watch() async* {
    yield _state;
    yield* _controller.stream;
  }

  @override
  Future<void> launchApp(String packageName) async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<bool>(
        'launchApp',
        {'packageName': packageName},
      );
    } on Exception {
      // Swallow — a failed launch shouldn't crash the launcher. A future
      // iteration can surface this in LauncherState as a transient error.
    }
  }

  @override
  Future<bool> enterKiosk() async {
    if (_disposed) return false;
    try {
      final success = await _channel.invokeMethod<bool>('enterKiosk');
      return success ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<dynamic> _methodCallHandler(MethodCall call) async {
    switch (call.method) {
      case 'showSsoForPackage':
        final pkg = call.arguments['packageName'] as String?;
        if (pkg != null) {
          _ssoAuthRequestsController.add(pkg);
        }
        break;
    }
  }

  @override
  Future<void> exitKiosk() async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<bool>('exitKiosk');
    } on Exception {
      // Best-effort — user may have already exited via OS gesture.
    }
    _mutate(_state.copyWith(isKiosk: false));
  }

  @override
  Future<void> refreshDefaultHome() async {
    if (_disposed) return;
    try {
      final bool? value = await _channel.invokeMethod<bool>('isDefaultHome');
      if (_disposed) return;
      if (value != _state.isDefaultHome) {
        _mutate(_state.copyWith(isDefaultHome: value));
      }
    } on Exception {
      // Leave previous value in place.
    }
  }

  @override
  Future<bool> requestDefaultHome() async {
    if (_disposed) return false;
    try {
      final bool? shown =
          await _channel.invokeMethod<bool>('requestDefaultHome');
      // The user might accept inside the system dialog before we get a
      // chance to re-poll on resume; refresh now so the banner clears
      // immediately when it should.
      await refreshDefaultHome();
      return shown == true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> submitExitPasscode(String passcode) async {
    if (_state.isLockedOutFromPasscode) return false;
    if (passcode == _passcode) {
      _mutate(_state.copyWith(failedPasscodeAttempts: 0, lockoutUntil: null));
      return true;
    }
    final int attempts = _state.failedPasscodeAttempts + 1;
    final DateTime? lockout = attempts >= 5
        ? DateTime.now().add(const Duration(minutes: 1))
        : null;
    _mutate(
      _state.copyWith(
        failedPasscodeAttempts: attempts,
        lockoutUntil: lockout,
      ),
    );
    return false;
  }

  @override
  Future<void> refresh() => _bootstrap();

  @override
  Future<bool> isSsoSessionValid() async {
    if (_disposed) return false;
    try {
      final bool? valid =
          await _channel.invokeMethod<bool>('isSsoSessionValid');
      return valid == true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<void> setSsoSession({
    String authMethod = 'local',
    String? accessToken,
    String? refreshToken,
    String? idToken,
    int? tokenExpiry,
    String? discoveryUrl,
    String? clientId,
  }) async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<bool>('setSsoSession', {
        'authMethod': authMethod,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'idToken': idToken,
        'tokenExpiry': tokenExpiry,
        'discoveryUrl': discoveryUrl,
        'clientId': clientId,
      });
    } on Exception {
      // Non-fatal.
    }
  }

  @override
  Future<Map<String, dynamic>?> getSsoSessionDetails() async {
    if (_disposed) return null;
    try {
      final result = await _channel
          .invokeMethod<Map<Object?, Object?>>('getSsoSessionDetails');
      if (result == null) return null;
      return result.map((k, v) => MapEntry(k.toString(), v));
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> clearSsoSession() async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<bool>('clearSsoSession');
    } on Exception {
      // Non-fatal.
    }
  }

  @override
  Future<Map<Object?, Object?>?> getManagedConfig() async {
    if (_disposed) return null;
    try {
      return await _channel
          .invokeMethod<Map<Object?, Object?>>('getManagedConfig');
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _pollTimer?.cancel();
    await _controller.close();
  }

  Future<void> _bootstrap() async {
    await _loadDeviceLabel();
    await _loadApps();
    await refreshDefaultHome();
    await _requestOverlayPermission();
    await _pollStatus();
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollStatus());
  }

  Future<void> _requestOverlayPermission() async {
    if (_disposed) return;
    try {
      final bool? has =
          await _channel.invokeMethod<bool>('hasOverlayPermission');
      if (has != true) {
        await _channel.invokeMethod<bool>('requestOverlayPermission');
      }
    } on Exception {
      // Non-fatal — overlay FAB just won't appear.
    }
  }

  Future<void> _loadDeviceLabel() async {
    if (_disposed) return;
    try {
      final String? label =
          await _channel.invokeMethod<String>('getDeviceLabel');
      if (label != null && label.isNotEmpty) {
        _mutate(_state.copyWith(deviceLabel: label));
      }
    } on Exception {
      // Non-fatal.
    }
  }

  Future<void> _loadApps() async {
    if (_disposed) return;
    try {
      final List<Object?>? raw =
          await _channel.invokeMethod<List<Object?>>('listLaunchableApps');
      if (raw == null) return;
      final List<ManagedApp> apps = raw
          .whereType<Map<Object?, Object?>>()
          .map(_decodeApp)
          .whereType<ManagedApp>()
          .toList(growable: false);
      _mutate(
        _state.copyWith(
          apps: apps,
          kioskConfig: KioskConfig(
            mode: _state.mode,
            allowedPackageNames:
                apps.map((a) => a.packageName).toList(growable: false),
            organizationName: _state.organizationName,
          ),
        ),
      );
    } on Exception {
      // Keep whatever list we already had.
    }
  }

  Future<void> _pollStatus() async {
    if (_disposed) return;
    int? battery;
    bool? wifi;
    bool? kiosk;
    try {
      battery = await _channel.invokeMethod<int>('getBatteryPercent');
    } on Exception {
      battery = null;
    }
    try {
      wifi = await _channel.invokeMethod<bool>('getWifiConnected');
    } on Exception {
      wifi = null;
    }
    try {
      kiosk = await _channel.invokeMethod<bool>('isInKiosk');
    } on Exception {
      kiosk = null;
    }
    if (_disposed) return;
    final bool kioskNext = kiosk ?? _state.isKiosk;
    if (battery != _state.batteryPercent ||
        wifi != _state.wifiConnected ||
        kioskNext != _state.isKiosk) {
      _mutate(
        _state.copyWith(
          batteryPercent: battery,
          wifiConnected: wifi,
          isKiosk: kioskNext,
        ),
      );
    }
  }

  ManagedApp? _decodeApp(Map<Object?, Object?> map) {
    final Object? pkg = map['packageName'];
    final Object? name = map['name'];
    if (pkg is! String || name is! String) return null;
    final Object? iconRaw = map['iconBytes'];
    final Uint8List? icon = iconRaw is Uint8List
        ? iconRaw
        : (iconRaw is List<int> ? Uint8List.fromList(iconRaw) : null);
    return ManagedApp(
      id: pkg,
      packageName: pkg,
      name: name,
      publisher: '',
      state: ManagedAppState.installed,
      iconUrl: '',
      iconBytes: icon,
    );
  }

  void _mutate(LauncherState next) {
    _state = next;
    if (!_controller.isClosed) _controller.add(next);
  }
}
