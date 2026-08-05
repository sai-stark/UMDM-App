import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The record the Keycloak admin service returns for a fully filled-in account,
/// verbatim from `UserRepresentation` in the API spec.
const _fullUser = {
  'id': '72afb815-5da6-47a0-8f4a-6472b237b3ee',
  'username': 'johndoe',
  'email': 'john.doe@example.com',
  'firstName': 'John',
  'lastName': 'Doe',
  'enabled': true,
  'emailVerified': true,
};

Widget _wrap(
  Widget child, {
  Locale locale = const Locale('en'),
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: kSupportedLocales,
      home: child,
    ),
  );
}

Override _account(AccountUser user) =>
    accountUserProvider.overrideWith((ref) async => user);

void main() {
  group('AccountUser', () {
    test('reads every field the account screen shows', () {
      final user = AccountUser.fromJson(_fullUser);

      expect(user.id, '72afb815-5da6-47a0-8f4a-6472b237b3ee');
      expect(user.username, 'johndoe');
      expect(user.email, 'john.doe@example.com');
      expect(user.firstName, 'John');
      expect(user.lastName, 'Doe');
      expect(user.enabled, isTrue);
      expect(user.emailVerified, isTrue);
      expect(user.fullName, 'John Doe');
      expect(user.initials, 'JD');
    });

    // The console sends "" for a field an administrator cleared. That is "not
    // known", not a value, and a spec row reading "Last name  —" would be
    // stating something the backend never said.
    test('a blank string is absent, not empty', () {
      final user = AccountUser.fromJson(const {
        'id': 'u1',
        'username': 'jdoe',
        'firstName': '  ',
        'lastName': '',
      });

      expect(user.firstName, isNull);
      expect(user.lastName, isNull);
      // Falls back through what the record does have.
      expect(user.fullName, 'jdoe');
      expect(user.initials, 'J');
    });

    test('an unnamed account has no name to show', () {
      final user = AccountUser.fromJson(const {'id': 'u1'});

      expect(user.fullName, isNull);
      expect(user.initials, isNull);
      expect(user.enabled, isNull);
      expect(user.emailVerified, isNull);
    });

    test('survives a round trip through the offline cache', () {
      final user = AccountUser.fromJson(_fullUser);
      final restored = AccountUser.fromJson(user.toJson());

      expect(restored.username, user.username);
      expect(restored.email, user.email);
      expect(restored.enabled, user.enabled);
      expect(restored.emailVerified, user.emailVerified);
    });
  });

  group('device summary', () {
    // The Keycloak id and the Android Enterprise user name both name a person,
    // but only one of them is something `/users/{userId}` will answer to.
    test('keeps the Keycloak user id apart from the AE resource name', () {
      final summary = DeviceSummary.fromJson(const {
        'id': 'd1',
        'deviceUser': 'enterprises/LC0123rq7u/users/113126822327673872752',
        'userId': '72afb815-5da6-47a0-8f4a-6472b237b3ee',
      });

      expect(summary.userId, '72afb815-5da6-47a0-8f4a-6472b237b3ee');
      expect(summary.deviceUser, startsWith('enterprises/'));
    });

    test('reads the id whichever spelling the console uses', () {
      expect(
        DeviceSummary.fromJson(const {'id': 'd1', 'user_id': 'u9'}).userId,
        'u9',
      );
      expect(DeviceSummary.fromJson(const {'id': 'd1'}).userId, isNull);
    });
  });

  group('AccountDetailScreen', () {
    testWidgets('reports the account the console holds', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AccountDetailScreen(),
          overrides: [_account(AccountUser.fromJson(_fullUser))],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('John Doe'), findsOneWidget);
      expect(find.text('johndoe'), findsOneWidget);
      expect(find.text('John'), findsOneWidget);
      expect(find.text('Doe'), findsOneWidget);
      // Email heads the report and is a row of its own, so it appears twice.
      expect(find.text('john.doe@example.com'), findsNWidgets(2));
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Enabled'), findsOneWidget);
    });

    testWidgets('says nothing about what the console did not send',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AccountDetailScreen(),
          overrides: [
            _account(
              AccountUser.fromJson(const {
                'id': 'u1',
                'username': 'jdoe',
                'firstName': 'J',
              }),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Section rules are set in caps by the dossier language.
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        find.text(en.accountSectionIdentity.toUpperCase()),
        findsOneWidget,
      );
      // No email and no verification flag, so the whole contact section goes,
      // rather than standing over a blank space.
      expect(find.text(en.accountSectionContact.toUpperCase()), findsNothing);
      expect(find.text(en.accountSectionStatus.toUpperCase()), findsNothing);
      expect(find.text(en.accountValueNotVerified), findsNothing);
    });

    testWidgets('a disabled account is stated, not just coloured',
        (tester) async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        _wrap(
          const AccountDetailScreen(),
          overrides: [
            _account(
              AccountUser.fromJson(const {
                'id': 'u1',
                'username': 'jdoe',
                'enabled': false,
              }),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(en.accountDisabledTitle), findsOneWidget);
      expect(find.text(en.accountValueDisabled), findsOneWidget);
    });

    testWidgets('speaks Hindi', (tester) async {
      final hi = await AppLocalizations.delegate.load(const Locale('hi'));

      await tester.pumpWidget(
        _wrap(
          const AccountDetailScreen(),
          locale: const Locale('hi'),
          overrides: [_account(AccountUser.fromJson(_fullUser))],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(hi.accountTitle), findsOneWidget);
      expect(find.text(hi.accountSpecUsername), findsOneWidget);
      expect(find.text(hi.accountSectionIdentity.toUpperCase()), findsOneWidget);
      expect(find.text(hi.accountValueVerified), findsOneWidget);
    });
  });

  group('Settings account card', () {
    testWidgets('names the person instead of saying they are unavailable',
        (tester) async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      var opened = 0;

      await tester.pumpWidget(
        _wrap(
          SettingsScreen(onAccountTap: () => opened++),
          overrides: [_account(AccountUser.fromJson(_fullUser))],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('John Doe'), findsOneWidget);
      expect(find.text('john.doe@example.com'), findsOneWidget);
      expect(find.text(en.settingsAccountUnavailable), findsNothing);

      await tester.tap(find.text('John Doe'));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('a locked-out account is visible without opening the record',
        (tester) async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));

      await tester.pumpWidget(
        _wrap(
          const SettingsScreen(),
          overrides: [
            _account(
              AccountUser.fromJson(const {
                'id': 'u1',
                'username': 'jdoe',
                'email': 'jdoe@cdot.in',
                'enabled': false,
              }),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(en.accountValueDisabled), findsOneWidget);
    });
  });
}
