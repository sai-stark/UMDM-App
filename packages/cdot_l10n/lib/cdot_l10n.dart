/// Shared localization surface for every CDOT UMDM package.
///
/// The generated [AppLocalizations] class lives here — rather than inside the
/// app binary — so feature packages (`cdot_companion_features`,
/// `cdot_launcher`) can look strings up too. A catalogue that only the app can
/// reach is a catalogue no screen can use, which is exactly how the language
/// picker ended up switching a locale that changed nothing on screen.
library cdot_l10n;

import 'package:flutter/widgets.dart';

import 'src/generated/app_localizations.dart';

export 'src/generated/app_localizations.dart' show AppLocalizations;

/// Every locale the app ships translations for. `MaterialApp.supportedLocales`
/// must be built from this so the picker and the delegate can never drift.
const List<Locale> kSupportedLocales = <Locale>[
  Locale('en'),
  Locale('hi'),
];

extension AppLocalizationsX on BuildContext {
  /// Shorthand for `AppLocalizations.of(context)`.
  AppLocalizations get l10n => AppLocalizations.of(this);
}
