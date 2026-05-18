import 'dart:async';

import 'package:cdot_core/cdot_core.dart';

import '../controller/launcher_controller.dart';

/// In-memory mock used by the standalone launcher app, widget tests, and
/// preview builds. Uses a fixed passcode of `12345678`.
class MockLauncherController implements LauncherController {
  MockLauncherController({
    DeviceMode mode = DeviceMode.kioskMulti,
    String organizationName = 'C-DOT',
    String deviceLabel = 'Field Tablet #A-214',
    String exitPasscode = '12345678',
  })  : _passcode = exitPasscode,
        _state = LauncherState(
          mode: mode,
          apps: _sampleApps,
          kioskConfig: _sampleKioskConfig(mode),
          organizationName: organizationName,
          deviceLabel: deviceLabel,
        );

  static const _sampleApps = <ManagedApp>[
    ManagedApp(
      id: '1',
      packageName: 'in.cdot.timesheet',
      name: 'Timesheet',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Work',
    ),
    ManagedApp(
      id: '2',
      packageName: 'in.cdot.inventory',
      name: 'Inventory',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Work',
    ),
    ManagedApp(
      id: '3',
      packageName: 'in.cdot.safety',
      name: 'Safety',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Compliance',
    ),
    ManagedApp(
      id: '4',
      packageName: 'in.cdot.messages',
      name: 'Announcements',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Communication',
    ),
    ManagedApp(
      id: '5',
      packageName: 'in.cdot.field_report',
      name: 'Field Report',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Work',
    ),
    ManagedApp(
      id: '6',
      packageName: 'in.cdot.fleet',
      name: 'Fleet',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Work',
    ),
    ManagedApp(
      id: '7',
      packageName: 'in.cdot.training',
      name: 'Training',
      publisher: 'C-DOT',
      state: ManagedAppState.updateAvailable,
      iconUrl: '',
      category: 'Learning',
    ),
    ManagedApp(
      id: '8',
      packageName: 'in.cdot.support',
      name: 'Helpdesk',
      publisher: 'C-DOT',
      state: ManagedAppState.installed,
      iconUrl: '',
      category: 'Support',
    ),
  ];

  static KioskConfig _sampleKioskConfig(DeviceMode mode) {
    return KioskConfig(
      mode: mode,
      allowedPackageNames: _sampleApps.map((a) => a.packageName).toList(),
      singleAppPackageName: mode == DeviceMode.kioskSingle
          ? 'in.cdot.timesheet'
          : null,
      webKioskUrl: mode == DeviceMode.webKiosk
          ? 'https://portal.cdot.in/'
          : null,
      organizationName: 'C-DOT',
    );
  }

  final String _passcode;
  LauncherState _state;
  final StreamController<LauncherState> _controller =
      StreamController<LauncherState>.broadcast();

  @override
  LauncherState get state => _state;

  @override
  Stream<String> get ssoAuthRequests => const Stream.empty();

  @override
  Stream<LauncherState> watch() async* {
    yield _state;
    yield* _controller.stream;
  }

  @override
  Future<void> launchApp(String packageName) async {
    // In the mock this is a no-op; the real implementation will use the
    // platform channel to hand the intent to the system.
  }

  @override
  Future<bool> enterKiosk() async => false;

  @override
  Future<void> exitKiosk() async {
    if (_state.isKiosk) _mutate(_state.copyWith(isKiosk: false));
  }

  @override
  Future<void> refreshDefaultHome() async {
    // Mock has no OS to query; pretend we're already the default so the
    // standalone preview build doesn't show the "set as default" banner.
    if (_state.isDefaultHome != true) {
      _mutate(_state.copyWith(isDefaultHome: true));
    }
  }

  @override
  Future<bool> requestDefaultHome() async => false;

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
  Future<void> refresh() async {
    _controller.add(_state);
  }

  @override
  Future<bool> isSsoSessionValid() async => false;

  @override
  Future<void> setSsoSession({
    String authMethod = 'local',
    String? accessToken,
    String? refreshToken,
    String? idToken,
    int? tokenExpiry,
    String? discoveryUrl,
    String? clientId,
  }) async {}

  @override
  Future<Map<String, dynamic>?> getSsoSessionDetails() async => null;

  @override
  Future<void> clearSsoSession() async {}

  @override
  Future<Map<Object?, Object?>?> getManagedConfig() async => null;

  @override
  Future<void> dispose() async {
    await _controller.close();
  }

  void _mutate(LauncherState next) {
    _state = next;
    _controller.add(next);
  }
}
