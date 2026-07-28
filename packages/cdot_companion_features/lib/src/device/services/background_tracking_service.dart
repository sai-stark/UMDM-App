import 'dart:async';
import 'dart:ui';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import 'mdm_config_service.dart';
import 'payload_service.dart';
import 'tracking_sync_controller.dart';

/// Runs location telemetry in an Android foreground service, so it keeps
/// reporting when the app is backgrounded, swiped away, or has not been opened
/// since the device booted.
///
/// ## Why a foreground service, and why a second isolate
///
/// Android has not allowed indefinite background execution since API 26. The
/// only way to stay alive is a foreground service holding an ongoing
/// notification, declared `foregroundServiceType="location"` (mandatory from
/// Android 14) and backed by `FOREGROUND_SERVICE_LOCATION`. The service hosts
/// a headless `FlutterEngine` running [backgroundTrackingEntrypoint], which is
/// a **separate isolate** from the UI.
///
/// ## Single owner
///
/// This isolate is the *only* place telemetry is posted from. [PayloadService]
/// keeps its session — access token, agentId, last-request time — in static
/// fields, and statics are per-isolate: a UI copy of the loop would run its own
/// handshake against its own session and neither side would see the other's
/// traffic. The UI observes this service through [BackgroundTrackingService.on]
/// instead of polling in parallel.
///
/// ## What the headless isolate can and cannot reach
///
/// The service builds its own engine, which receives only the channels
/// registered by `GeneratedPluginRegistrant` — i.e. plugin packages. Managed
/// config, provisioning state and the SSAID therefore live in the
/// `cdot_security` plugin (`ManagedDeviceChannel`), not in `MainActivity`.
/// Anything still registered on the Activity is unavailable here.
class BackgroundTrackingService {
  BackgroundTrackingService._();

  /// Set by the UI once the device is enrolled. The boot-started isolate has no
  /// screen and no Riverpod scope to ask, and `enrollmentCompleteProvider` is
  /// in-memory only, so manual (non-DPC) enrollment has to leave a durable
  /// trace or the service could never tell an enrolled device from a fresh
  /// install.
  static const String _enrolledKey = 'tracking::enrolled';

  /// App Check debug token, handed over by `main()` so the headless isolate can
  /// activate App Check the same way the UI does. Debug builds only: the token
  /// is registered per-project in the Firebase console, and an isolate that
  /// minted its own would fail attestation and fall back to the placeholder.
  static const String _appCheckDebugTokenKey = 'tracking::appcheck_debug_token';

  /// Method names on the wire between the service and the UI.
  static const String eventCycle = 'telemetry.cycle';
  static const String commandSyncNow = 'telemetry.syncNow';
  static const String commandReloadConfig = 'telemetry.reloadConfig';
  static const String commandStop = 'telemetry.stop';

  /// Registers the service and its boot receiver, and starts it when the device
  /// is already enrolled.
  ///
  /// Must run in the UI isolate, from `main()`. It stores the entrypoint's
  /// callback handle where the plugin's `BOOT_COMPLETED` receiver can find it —
  /// which is why a device that has never once opened the app will not
  /// boot-start. Android also withholds `BOOT_COMPLETED` from apps in the
  /// stopped state (never launched, or force-stopped by the user).
  static Future<void> initialize({String? appCheckDebugToken}) async {
    if (kDebugMode && appCheckDebugToken != null) {
      try {
        final sp = await SharedPreferences.getInstance();
        await sp.setString(_appCheckDebugTokenKey, appCheckDebugToken);
      } catch (_) {
        // Non-fatal: the isolate falls back to an unpinned debug provider.
      }
    }

    final service = FlutterBackgroundService();

    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: backgroundTrackingEntrypoint,
        // Started explicitly below once enrollment is confirmed, rather than
        // the instant this runs — an unenrolled device has nothing to report
        // and should not be showing a tracking notification.
        autoStart: false,
        autoStartOnBoot: true,
        isForegroundMode: true,
        notificationChannelId: AppConstants.trackingNotificationChannelId,
        foregroundServiceNotificationId: AppConstants.trackingNotificationId,
        initialNotificationTitle: 'CDOT UMDM',
        initialNotificationContent: 'Starting location reporting…',
        foregroundServiceTypes: const [AndroidForegroundType.location],
      ),
      iosConfiguration: IosConfiguration(autoStart: false),
    );

    if (await isEnrolled()) {
      await start();
    }
  }

  /// Starts the service if it is not already running.
  static Future<void> start() async {
    final service = FlutterBackgroundService();
    if (await service.isRunning()) return;
    debugPrint('[BackgroundTracking] starting foreground service.');
    await service.startService();
  }

  /// Stops the service. Called on unenroll — a device that is no longer managed
  /// must stop reporting its location, and stop saying that it is.
  static Future<void> stop() async {
    final service = FlutterBackgroundService();
    if (!await service.isRunning()) return;
    debugPrint('[BackgroundTracking] stopping foreground service.');
    service.invoke(commandStop);
  }

  static Future<bool> isRunning() => FlutterBackgroundService().isRunning();

  /// Posts one payload immediately, off-schedule.
  static void syncNow() => FlutterBackgroundService().invoke(commandSyncNow);

  /// Tells the service to re-read managed config. The UI receives
  /// `ACTION_APPLICATION_RESTRICTIONS_CHANGED` through an Activity-scoped
  /// receiver the service cannot see, so it has to be relayed.
  static void reloadConfig() =>
      FlutterBackgroundService().invoke(commandReloadConfig);

  /// Results of each pass of the loop, as they happen.
  static Stream<TrackingCycleResult> cycles() => FlutterBackgroundService()
      .on(eventCycle)
      .map(TrackingCycleResult.fromMap)
      .where((r) => r != null)
      .cast<TrackingCycleResult>();

  // ── Durable enrollment flag ────────────────────────────────────────────

  /// Records that this device is enrolled, and starts the service.
  static Future<void> markEnrolled() async {
    await _writeEnrolled(true);
    await start();
  }

  /// Clears the flag and stops reporting.
  static Future<void> markUnenrolled() async {
    await _writeEnrolled(false);
    await stop();
  }

  /// Whether telemetry should be running on this device.
  ///
  /// DPC management is the stronger signal and is checked first: a
  /// fully-managed or work-profile device is enrolled by definition, and that
  /// stays true across a factory boot when no flag has been written yet. The
  /// stored flag covers manual enrollment, where no DPC owns the profile.
  static Future<bool> isEnrolled() async {
    final provisioning = await MdmConfigService().getProvisioningState();
    if (provisioning.isManaged) return true;

    final config = await MdmConfigService().load();
    if (config.isEnrolledViaProfile) return true;

    try {
      final sp = await SharedPreferences.getInstance();
      return sp.getBool(_enrolledKey) ?? false;
    } catch (e) {
      debugPrint('[BackgroundTracking] enrollment flag unreadable ($e).');
      return false;
    }
  }

  static Future<void> _writeEnrolled(bool value) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_enrolledKey, value);
    } catch (e) {
      debugPrint('[BackgroundTracking] could not persist enrollment ($e).');
    }
  }

  /// Stands Firebase up inside the headless isolate.
  ///
  /// `main()` only initialises it for the UI isolate, and the handshake asks
  /// App Check for the Play Integrity token that Phase 4 sends. Without this
  /// the call throws and the handoff falls back to the debug placeholder, which
  /// a hardened backend is entitled to refuse.
  ///
  /// Options are read from the native `google-services.json` rather than the
  /// generated `DefaultFirebaseOptions`, which lives in the app module and is
  /// not visible from this package. They are the same values.
  static Future<void> initialiseFirebase() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      String? debugToken;
      if (kDebugMode) {
        try {
          final sp = await SharedPreferences.getInstance();
          debugToken = sp.getString(_appCheckDebugTokenKey);
        } catch (_) {
          // Fall through to an unpinned debug provider.
        }
      }

      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? AndroidDebugProvider(debugToken: debugToken)
            : const AndroidPlayIntegrityProvider(),
      );
    } catch (e) {
      // The handshake degrades to its placeholder attestation rather than not
      // running at all, so this must not take the service down.
      debugPrint('[BackgroundTracking] Firebase/App Check unavailable ($e).');
    }
  }
}

/// Entrypoint of the headless telemetry isolate.
///
/// Top-level and annotated `@pragma('vm:entry-point')` so the AOT compiler
/// keeps it and the plugin can look it up by callback handle after a reboot.
@pragma('vm:entry-point')
Future<void> backgroundTrackingEntrypoint(ServiceInstance service) async {
  // A fresh isolate has no plugin registry of its own — without this, every
  // MethodChannel call below (geolocator, shared_preferences, the keystore
  // that signs DPoP proofs) throws MissingPluginException.
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();

  debugPrint('[BackgroundTracking] isolate started.');

  await BackgroundTrackingService.initialiseFirebase();

  var config = await MdmConfigService().load();

  // Enrollment is re-checked here, not just at start(): the service can be
  // launched by the plugin's BOOT_COMPLETED receiver without any UI having run
  // this boot, and a device unenrolled since the flag was written must not
  // resume reporting.
  if (!await BackgroundTrackingService.isEnrolled()) {
    debugPrint('[BackgroundTracking] device not enrolled — stopping service.');
    await service.stopSelf();
    return;
  }

  if (service is AndroidServiceInstance) {
    await service.setAsForegroundService();
  }

  late final TrackingSyncController controller;

  Future<void> updateNotification(TrackingCycleResult result) async {
    if (service is! AndroidServiceInstance) return;
    if (!await service.isForegroundService()) return;

    final String content;
    switch (result.outcome) {
      case TrackingCycleOutcome.sent:
        content = 'Location reported ${_clockOf(result.at)}';
      case TrackingCycleOutcome.sentWithoutLocation:
        content = 'Reported without a location (${result.locationStatus})';
      case TrackingCycleOutcome.offline:
        content = 'Offline — will report when the network returns';
      case TrackingCycleOutcome.failed:
        content = 'Could not reach the management server';
    }

    await service.setForegroundNotificationInfo(
      title: 'CDOT UMDM',
      content: content,
    );
  }

  controller = TrackingSyncController(
    config,
    autoStart: false,
    inForegroundService: true,
    onCycle: (result) {
      // Mirrored to the UI isolate, which shows it instead of running a
      // second loop of its own.
      service.invoke(BackgroundTrackingService.eventCycle, result.toMap());
      updateNotification(result);
    },
  );

  service.on(BackgroundTrackingService.commandSyncNow).listen((_) {
    debugPrint('[BackgroundTracking] on-demand sync requested.');
    controller.syncNow();
  });

  service.on(BackgroundTrackingService.commandReloadConfig).listen((_) async {
    config = await MdmConfigService().load();
    debugPrint('[BackgroundTracking] managed config reloaded.');
    controller.applyConfig(config);
  });

  service.on(BackgroundTrackingService.commandStop).listen((_) async {
    debugPrint('[BackgroundTracking] stop requested.');
    controller.dispose();
    await service.stopSelf();
  });

  if (!config.autoRefreshEnabled) {
    debugPrint(
      '[BackgroundTracking] auto_refresh_enabled is false — service is up but '
      'idle; only on-demand syncs will post.',
    );
    return;
  }

  controller.start();
}

/// `HH:MM`, for the notification line. Deliberately not `intl`-formatted: the
/// notification is rebuilt from a headless isolate that has no locale loaded.
String _clockOf(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
