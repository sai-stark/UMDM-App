import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User-selected theme mode. Persisted to platform storage in a later phase.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

/// Selected locale. `null` means follow system.
final localeProvider = StateProvider<Locale?>((ref) => null);

/// Notification group toggles. Mutable map is kept behind a notifier so
/// widgets can `ref.watch` individual booleans without reconstructing the
/// whole map.
class NotificationPrefs extends StateNotifier<Map<String, bool>> {
  NotificationPrefs()
      : super(const {
          'announcements': true,
          'compliance': true,
          'app_updates': false,
          'maintenance': true,
        });

  void toggle(String key) {
    state = {...state, key: !(state[key] ?? false)};
  }
}

final notificationPrefsProvider =
    StateNotifierProvider<NotificationPrefs, Map<String, bool>>(
  (ref) => NotificationPrefs(),
);
