import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ships exactly English and Hindi', () {
    expect(
      kSupportedLocales,
      const <Locale>[Locale('en'), Locale('hi')],
    );
  });

  test('every supported locale resolves a delegate', () {
    for (final locale in kSupportedLocales) {
      expect(
        AppLocalizations.delegate.isSupported(locale),
        isTrue,
        reason: 'no generated delegate for $locale',
      );
    }
  });

  test('a dropped locale is no longer supported', () {
    expect(AppLocalizations.delegate.isSupported(const Locale('te')), isFalse);
  });
}
