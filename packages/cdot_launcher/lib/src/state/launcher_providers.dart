import 'dart:io' show Platform;

import 'package:cdot_core/cdot_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controller/android_launcher_controller.dart';
import '../controller/launcher_controller.dart';
import '../mock/mock_launcher_controller.dart';

/// The [LauncherController] in effect for the current runtime.
///
/// On Android, returns an [AndroidLauncherController] that reads installed
/// apps and device status via platform channel. Everywhere else (web,
/// desktop, tests) the mock is used.
///
/// The main MDM app (or a test) can override this provider with a custom
/// controller if it needs AMAPI-backed behavior or deterministic mock state.
final launcherControllerProvider = Provider<LauncherController>((ref) {
  final LauncherController controller = _defaultController();
  ref.onDispose(controller.dispose);
  return controller;
});

LauncherController _defaultController() {
  if (kIsWeb) return MockLauncherController();
  if (Platform.isAndroid) return AndroidLauncherController();
  return MockLauncherController();
}

/// Current launcher state stream.
final launcherStateProvider = StreamProvider<LauncherState>((ref) {
  return ref.watch(launcherControllerProvider).watch();
});

/// Only the apps. Useful to avoid rebuilding the whole screen when ticking
/// time or passcode state.
final launcherAppsProvider = Provider<List<ManagedApp>>((ref) {
  return ref.watch(launcherStateProvider).maybeWhen(
        data: (s) => s.apps,
        orElse: () => const <ManagedApp>[],
      );
});
