import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controller/launcher_controller.dart';
import '../mock/mock_launcher_controller.dart';

/// The [LauncherController] in effect for the current runtime.
///
/// The standalone launcher app and previews use the default (mock)
/// implementation. The main MDM app overrides this with a controller backed
/// by AMAPI managed configuration at launch time.
final launcherControllerProvider = Provider<LauncherController>((ref) {
  final LauncherController controller = MockLauncherController();
  ref.onDispose(controller.dispose);
  return controller;
});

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
