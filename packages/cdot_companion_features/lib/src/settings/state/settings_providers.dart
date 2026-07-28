import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-selected theme mode. Persisted to platform storage in a later phase.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

/// Selected app language. Always one of [kSupportedLocales].
///
/// The app ships two languages and English is the default, so there is no
/// "follow the system" state to represent: whatever the device is set to, the
/// app opens in English until someone flips the toggle. Backed by
/// [LocaleController] so the choice survives a restart — a language switch that
/// forgets on relaunch reads as "language change not working" just as much as
/// one that never applied.
final localeProvider =
    StateNotifierProvider<LocaleController, Locale>((ref) => LocaleController());

/// Holds the selected language and mirrors it into [SharedPreferences].
///
/// The initial state is [defaultLocale] and the stored value is applied as soon
/// as the async read resolves, so the first frame never blocks on disk.
class LocaleController extends StateNotifier<Locale> {
  LocaleController() : super(defaultLocale) {
    _restore();
  }

  /// The language a fresh install starts in.
  static const Locale defaultLocale = Locale('en');

  static const String _prefsKey = 'settings.locale';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefsKey);
      if (code == null || code.isEmpty) return;
      final restored = Locale(code);
      // Ignore a stored language we no longer ship (e.g. a build that dropped
      // a locale) rather than handing MaterialApp an unsupported locale.
      if (!kSupportedLocales.contains(restored)) return;
      if (mounted) state = restored;
    } catch (_) {
      // Storage unavailable (tests, restricted profile) — stay on the default.
    }
  }

  /// Applies [locale] immediately and persists it.
  Future<void> set(Locale locale) async {
    if (!kSupportedLocales.contains(locale)) return;
    state = locale;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, locale.languageCode);
    } catch (_) {
      // Best-effort persistence; the in-memory switch has already happened.
    }
  }
}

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
