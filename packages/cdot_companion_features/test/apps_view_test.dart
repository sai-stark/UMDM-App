import 'package:cdot_companion_features/cdot_companion_features.dart';
import 'package:cdot_companion_features/src/app_catalog/models/device_application.dart';
import 'package:cdot_companion_features/src/app_catalog/state/device_applications_providers.dart';
import 'package:cdot_design_system/cdot_design_system.dart';
import 'package:cdot_l10n/cdot_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Console inventory: one work app, one ordinary app, one system package.
final _inventory = <DeviceApplication>[
  DeviceApplication.fromJson(const {
    'id': '1',
    'name': 'UMDM',
    'displayName': 'UMDM',
    'packageName': 'com.cdotb.umdm.companion',
    'versionName': '1.0.16',
    'state': 'INSTALLED',
    'userFacingType': 'USER_FACING',
  }),
  DeviceApplication.fromJson(const {
    'id': '2',
    'name': 'Notes',
    'displayName': 'Notes',
    'packageName': 'com.example.notes',
    'versionName': '4.2',
    'state': 'INSTALLED',
    'userFacingType': 'USER_FACING',
  }),
  DeviceApplication.fromJson(const {
    'id': '3',
    'name': 'Phone Services',
    'packageName': 'com.android.phone',
    'versionName': '16',
    'state': 'INSTALLED',
    'userFacingType': 'NOT_USER_FACING',
    'applicationSource': 'SYSTEM_APP_FACTORY_VERSION',
  }),
];

/// Two policies for the same package, as a real profile carries — one per
/// published version — plus one the device has never installed.
final _profile = AndroidProfile.fromJson(const {
  'id': 'p1',
  'name': 'UI Test',
  'applicationPolicies': [
    {
      'applicationName': 'UMDM',
      'packageName': 'com.cdotb.umdm.companion',
      'applicationVersion': '1.0.0',
      'installType': 'INSTALL_REMOVABLE',
      'modificationTime': '2026-06-23T04:31:47.627799Z',
    },
    {
      'applicationName': 'UMDM',
      'packageName': 'com.cdotb.umdm.companion',
      'applicationVersion': '1.0.16',
      'installType': 'FORCE_INSTALLED',
      'modificationTime': '2026-07-27T11:31:53.169670883Z',
    },
    {
      'applicationName': 'Paytm for Business',
      'packageName': 'com.paytm.business',
      'applicationVersion': '9.33.5',
      'installType': 'INSTALL_REMOVABLE',
      'modificationTime': '2026-06-23T06:20:31.728711274Z',
    },
  ],
});

/// The handset: knows about UMDM and Phone Services, plus a camera app the
/// console has never seen.
final _installed = <InstalledApp>[
  const InstalledApp(
    packageName: 'com.cdotb.umdm.companion',
    label: 'UMDM',
    versionName: '1.0.16',
    launchable: true,
  ),
  const InstalledApp(
    packageName: 'com.android.phone',
    label: 'Phone Services',
    systemApp: true,
  ),
  const InstalledApp(
    packageName: 'com.example.camera',
    label: 'Camera',
    versionName: '2.0',
    launchable: true,
  ),
];

List<Override> _overrides({
  List<DeviceApplication>? inventory,
  List<InstalledApp>? installed,
  AndroidProfile? profile,
}) =>
    [
      deviceApplicationsProvider
          .overrideWith((ref) async => inventory ?? _inventory),
      deviceProfileProvider.overrideWith((ref) async => profile ?? _profile),
      installedAppsProvider.overrideWith((ref) async => installed ?? _installed),
    ];

Widget _wrap(Widget child, List<Override> overrides) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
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

void main() {
  group('AppsView', () {
    test('keeps the newest policy per package and sorts work apps by name',
        () async {
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      final view = await container.read(appsViewProvider.future);

      expect(
        view.work.map((w) => w.packageName),
        ['com.paytm.business', 'com.cdotb.umdm.companion'],
      );
      // The 1.0.0 policy is superseded by the later 1.0.16 one.
      expect(view.work.last.policy.applicationVersion, '1.0.16');
      expect(view.work.last.policy.installType, 'FORCE_INSTALLED');
    });

    test('says which work apps the device does not actually have', () async {
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      final view = await container.read(appsViewProvider.future);
      final byPackage = {for (final w in view.work) w.packageName: w};

      expect(byPackage['com.cdotb.umdm.companion']!.installedLocally, isTrue);
      expect(byPackage['com.paytm.business']!.installedLocally, isFalse);
    });

    test('leaves local installation unknown when the platform cannot answer',
        () async {
      final container =
          ProviderContainer(overrides: _overrides(installed: const []));
      addTearDown(container.dispose);

      final view = await container.read(appsViewProvider.future);

      expect(view.deviceInventoryAvailable, isFalse);
      // Unknown, not "missing" — an empty package list is the absence of an
      // answer, and a warning tag would be a fabricated one.
      expect(view.work.every((w) => w.installedLocally == null), isTrue);
      expect(view.unsynced, isEmpty);
    });

    test('splits the console inventory into recognisable and system rows',
        () async {
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      final view = await container.read(appsViewProvider.future);

      expect(
        view.userApps.map((a) => a.packageName),
        ['com.example.notes', 'com.cdotb.umdm.companion'],
      );
      expect(view.systemApps.map((a) => a.packageName), ['com.android.phone']);
      expect(view.inventoryCount, 3);
    });

    test('reports packages the console has never seen', () async {
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      final view = await container.read(appsViewProvider.future);

      expect(view.unsynced.map((a) => a.packageName), ['com.example.camera']);
    });

    test('drops work apps rather than the screen when no profile resolves',
        () async {
      final container = ProviderContainer(
        overrides: [
          deviceApplicationsProvider.overrideWith((ref) async => _inventory),
          deviceProfileProvider
              .overrideWith((ref) async => throw Exception('no profile')),
          installedAppsProvider.overrideWith((ref) async => _installed),
        ],
      );
      addTearDown(container.dispose);

      final view = await container.read(appsViewProvider.future);

      expect(view.work, isEmpty);
      expect(view.userApps, isNotEmpty);
    });
  });

  group('InstalledAppsService', () {
    const channel = MethodChannel('com.cdot.guard_device_track/installed_apps');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('asks the platform once per package, hit or miss', () async {
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getIcon') {
          calls++;
          return null;
        }
        return null;
      });

      final service = InstalledAppsService();
      expect(await service.icon('com.example.camera'), isNull);
      expect(await service.icon('com.example.camera'), isNull);
      expect(calls, 1);
      expect(service.isResolved('com.example.camera'), isTrue);
    });

    test('answers empty on a platform with no implementation', () async {
      final service = InstalledAppsService();
      expect(await service.listApps(), isEmpty);
      expect(await service.icon('com.example.camera'), isNull);
    });
  });

  group('AppCatalogScreen', () {
    // Tall surface: the inventory rows build lazily, so a phone-sized viewport
    // would leave half the report unbuilt and the assertions meaningless.
    setUp(() {
      final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views
          .first;
      view.physicalSize = const Size(1000, 3000);
      view.devicePixelRatio = 1.0;
    });

    tearDown(() {
      final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views
          .first;
      view.resetPhysicalSize();
      view.resetDevicePixelRatio();
    });

    testWidgets('leads with work apps, then drift, then the inventory',
        (tester) async {
      await tester.pumpWidget(_wrap(const AppCatalogScreen(), _overrides()));
      await tester.pumpAndSettle();

      expect(find.text('WORK APPS · 2'), findsOneWidget);
      expect(find.text('NOT SYNCED · 1'), findsOneWidget);
      expect(find.text('ALL APPS · 3'), findsOneWidget);

      final work = tester.getTopLeft(find.text('WORK APPS · 2')).dy;
      final unsynced = tester.getTopLeft(find.text('NOT SYNCED · 1')).dy;
      final all = tester.getTopLeft(find.text('ALL APPS · 3')).dy;
      expect(work, lessThan(unsynced));
      expect(unsynced, lessThan(all));
    });

    testWidgets('keeps system packages one tap away, never removed',
        (tester) async {
      await tester.pumpWidget(_wrap(const AppCatalogScreen(), _overrides()));
      await tester.pumpAndSettle();

      expect(find.text('Phone Services'), findsNothing);

      await tester.tap(find.text('Show 1 system app'));
      await tester.pumpAndSettle();

      expect(find.text('Phone Services'), findsOneWidget);
    });

    testWidgets('gives every row an icon, even with no platform artwork',
        (tester) async {
      await tester.pumpWidget(_wrap(const AppCatalogScreen(), _overrides()));
      await tester.pumpAndSettle();

      // Camera, Notes, UMDM (inventory), Paytm + UMDM (work) — every row has a
      // tile whether or not the package manager could supply the real icon.
      expect(find.byType(AppIcon), findsNWidgets(5));
    });
  });
}
