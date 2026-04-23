import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the current user has completed enrollment. Drives the splash
/// redirect in the router. This is mock-state during the scaffolding phase —
/// the native integration will hydrate it from the platform.
final enrollmentCompleteProvider = StateProvider<bool>((ref) => false);

/// Whether the app should present the kiosk launcher as the primary surface.
/// Wired to `DeviceMode` once the AMAPI listener is in place.
final kioskModeProvider = StateProvider<DeviceMode>((ref) => DeviceMode.agent);
