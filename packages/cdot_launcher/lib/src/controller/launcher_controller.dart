import 'package:cdot_core/cdot_core.dart';

/// State for the launcher at any point in time.
class LauncherState {
  const LauncherState({
    required this.mode,
    required this.apps,
    required this.kioskConfig,
    this.organizationName,
    this.deviceLabel,
    this.failedPasscodeAttempts = 0,
    this.lockoutUntil,
    this.batteryPercent,
    this.wifiConnected,
    this.isKiosk = false,
    this.isDefaultHome,
  });

  const LauncherState.initial()
      : mode = DeviceMode.agent,
        apps = const [],
        kioskConfig = null,
        organizationName = null,
        deviceLabel = null,
        failedPasscodeAttempts = 0,
        lockoutUntil = null,
        batteryPercent = null,
        wifiConnected = null,
        isKiosk = false,
        isDefaultHome = null;

  final DeviceMode mode;
  final List<ManagedApp> apps;
  final KioskConfig? kioskConfig;
  final String? organizationName;
  final String? deviceLabel;
  final int failedPasscodeAttempts;
  final DateTime? lockoutUntil;

  /// Runtime device state — populated by the Android controller, null in
  /// the mock and on non-Android platforms.
  final int? batteryPercent;
  final bool? wifiConnected;

  /// `true` once the host has confirmed we're in Android lock-task
  /// (screen-pinning) mode. Mock always returns `false`.
  final bool isKiosk;

  /// `true` if this app is the user's default Home/launcher, `false` if a
  /// different launcher (or the resolver) wins, `null` while we haven't
  /// asked the OS yet (or on non-Android platforms).
  final bool? isDefaultHome;

  bool get isLockedOutFromPasscode {
    final DateTime? until = lockoutUntil;
    if (until == null) return false;
    return DateTime.now().isBefore(until);
  }

  LauncherState copyWith({
    DeviceMode? mode,
    List<ManagedApp>? apps,
    KioskConfig? kioskConfig,
    String? organizationName,
    String? deviceLabel,
    int? failedPasscodeAttempts,
    DateTime? lockoutUntil,
    int? batteryPercent,
    bool? wifiConnected,
    bool? isKiosk,
    bool? isDefaultHome,
  }) {
    return LauncherState(
      mode: mode ?? this.mode,
      apps: apps ?? this.apps,
      kioskConfig: kioskConfig ?? this.kioskConfig,
      organizationName: organizationName ?? this.organizationName,
      deviceLabel: deviceLabel ?? this.deviceLabel,
      failedPasscodeAttempts:
          failedPasscodeAttempts ?? this.failedPasscodeAttempts,
      lockoutUntil: lockoutUntil ?? this.lockoutUntil,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      wifiConnected: wifiConnected ?? this.wifiConnected,
      isKiosk: isKiosk ?? this.isKiosk,
      isDefaultHome: isDefaultHome ?? this.isDefaultHome,
    );
  }
}

/// Abstract interface the launcher UI drives.
///
/// The main MDM app will provide a concrete implementation backed by AMAPI
/// managed configuration. The standalone launcher app and tests use the
/// in-memory [MockLauncherController].
abstract class LauncherController {
  /// Streams the current launcher state to listeners. Emits at least once
  /// synchronously (or on first await) with the current snapshot.
  Stream<LauncherState> watch();

  /// Snapshot of the current state for one-shot reads.
  LauncherState get state;

  /// Stream of package names that require SSO authentication.
  /// Emitted when the native side backgrounds an app for auth.
  Stream<String> get ssoAuthRequests;

  /// Launch an app by package name. Implementations should no-op if the
  /// package isn't in [LauncherState.apps].
  Future<void> launchApp(String packageName);

  /// Validate an admin exit passcode. Returns `true` if the passcode is
  /// correct and the caller may exit kiosk mode; returns `false` otherwise
  /// and increments the failed-attempts counter.
  Future<bool> submitExitPasscode(String passcode);

  /// Enter Android lock-task (screen-pinning) mode. Returns `true` on
  /// success. The mock always returns `false` since there's no OS to pin.
  Future<bool> enterKiosk();

  /// Leave lock-task mode. No-op if not currently pinned.
  Future<void> exitKiosk();

  /// Re-query the OS for whether this app is the default Home. Pushes the
  /// result into [LauncherState.isDefaultHome]. Cheap; safe to call on
  /// resume.
  Future<void> refreshDefaultHome();

  /// Ask the OS to make this app the default Home. On Android 10+ this
  /// shows the system "Set as default Home app?" dialog; on older devices
  /// it opens Settings → Default apps → Home. Returns `true` if a UI was
  /// shown.
  Future<bool> requestDefaultHome();

  /// Request a reload (e.g. after a policy push). Fire-and-forget.
  Future<void> refresh();

  /// Check if the native SSO session (SharedPreferences) is still valid.
  /// Returns `true` if the session was set within the last session duration.
  Future<bool> isSsoSessionValid();

  /// Write the current timestamp as the SSO session start to native
  /// SharedPreferences so that the overlay service recognizes it.
  ///
  /// For OIDC sessions, also stores the tokens and IdP config so the
  /// native [KioskOverlayService] can validate and refresh them.
  Future<void> setSsoSession({
    String authMethod = 'local',
    String? accessToken,
    String? refreshToken,
    String? idToken,
    int? tokenExpiry,
    String? discoveryUrl,
    String? clientId,
  });

  /// Reads the stored SSO session details from native SharedPreferences.
  /// Returns a map with keys: authMethod, accessToken, refreshToken,
  /// idToken, tokenExpiryMs, discoveryUrl, clientId, username.
  Future<Map<String, dynamic>?> getSsoSessionDetails();

  /// Clears the SSO session from native SharedPreferences.
  Future<void> clearSsoSession();

  /// Fetch the current managed configuration snapshot from the platform.
  /// Returns a map of config keys → values, or `null` on non-Android.
  Future<Map<Object?, Object?>?> getManagedConfig();

  /// Dispose of any held resources (timers, platform listeners, etc).
  Future<void> dispose();
}
