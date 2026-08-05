import 'package:cdot_companion_features/src/device/config/app_config.dart';
import 'package:cdot_companion_features/src/device/models/geo_payload.dart';
import 'package:cdot_companion_features/src/device/services/location_service.dart';
import 'package:cdot_companion_features/src/device/services/location_spoof_detector.dart';
import 'package:cdot_companion_features/src/device/services/payload_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A stand-in for the native side, so the whole detector can be exercised
/// off-device.
const _channel = MethodChannel('test/location_spoof');

void _mockNative(Map<String, Object?> response) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
    expect(call.method, 'inspectEnvironment');
    return response;
  });
}

/// The environment of a device with nothing wrong with it.
const _cleanNative = <String, Object?>{
  'mockLocationApps': <String>[],
  'mockPermissionApps': <String>[],
  'legacyMockSettingEnabled': false,
  'spoofAppsFound': <String>[],
  'developerOptionsEnabled': false,
};

SpoofObservation _fix({
  bool isMocked = false,
  double latitude = 28.6139,
  double longitude = 77.2090,
  double? accuracy = 8.5,
  double? altitude = 216.3,
  double? speed = 1.2,
  double? heading = 90.0,
  DateTime? at,
}) =>
    SpoofObservation(
      isMocked: isMocked,
      latitude: latitude,
      longitude: longitude,
      timestamp: at ?? DateTime(2026, 7, 27, 10),
      accuracy: accuracy,
      altitude: altitude,
      speed: speed,
      heading: heading,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(LocationSpoofDetector.resetHistory);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  group('confidence mapping', () {
    test('no signals is a clean pass', () {
      expect(
        LocationSpoofDetector.scoreSignals(const {}),
        SpoofConfidence.none,
      );
    });

    test('each conclusive signal alone is high', () {
      for (final signal in const [
        SpoofSignal.mockProviderFlag,
        SpoofSignal.mockLocationAppActive,
        SpoofSignal.legacyMockSetting,
        SpoofSignal.impossibleDisplacement,
      ]) {
        expect(
          LocationSpoofDetector.scoreSignals({signal}),
          SpoofConfidence.high,
          reason: '$signal must be conclusive on its own',
        );
      }
    });

    test('a spoofing app installed but idle is medium, not high', () {
      expect(
        LocationSpoofDetector.scoreSignals(
          const {SpoofSignal.knownSpooferInstalled},
        ),
        SpoofConfidence.medium,
      );
    });

    test('weak signals never add up to a block', () {
      // Every context signal at once is still not evidence that this fix was
      // faked, and must not cost the user their location reporting.
      expect(
        LocationSpoofDetector.scoreSignals(const {
          SpoofSignal.mockPermissionHolder,
          SpoofSignal.sensorAnomaly,
          SpoofSignal.developerOptions,
        }),
        SpoofConfidence.low,
      );
    });

    test('an idle spoofer alongside context signals stays medium', () {
      expect(
        LocationSpoofDetector.scoreSignals(const {
          SpoofSignal.knownSpooferInstalled,
          SpoofSignal.mockPermissionHolder,
          SpoofSignal.sensorAnomaly,
        }),
        SpoofConfidence.medium,
      );
    });

    test('context-only signals stay low', () {
      for (final signal in const [
        SpoofSignal.developerOptions,
        SpoofSignal.sensorAnomaly,
        SpoofSignal.mockPermissionHolder,
      ]) {
        expect(
          LocationSpoofDetector.scoreSignals({signal}),
          SpoofConfidence.low,
          reason: '$signal is context, not evidence',
        );
      }
    });

    test('low and none never block; high always does', () {
      const low = SpoofReport(
        confidence: SpoofConfidence.low,
        signals: {SpoofSignal.developerOptions},
      );
      const medium = SpoofReport(
        confidence: SpoofConfidence.medium,
        signals: {SpoofSignal.knownSpooferInstalled},
      );
      const high = SpoofReport(
        confidence: SpoofConfidence.high,
        signals: {SpoofSignal.mockProviderFlag},
      );

      expect(low.blocked(), isFalse);
      expect(low.blocked(strict: true), isFalse);
      expect(medium.blocked(), isFalse);
      expect(medium.blocked(strict: true), isTrue);
      expect(high.blocked(), isTrue);
      expect(high.blocked(strict: true), isTrue);
    });
  });

  group('sensor heuristic', () {
    test('a plausible reading is not an anomaly', () {
      expect(LocationSpoofDetector.hasSensorAnomaly(_fix()), isFalse);
    });

    test('zero accuracy alone is not an anomaly', () {
      // Network and fused-provider fixes report 0 on several devices.
      expect(
        LocationSpoofDetector.hasSensorAnomaly(_fix(accuracy: 0)),
        isFalse,
      );
    });

    test('altitude, speed and heading all flat with near-zero accuracy', () {
      expect(
        LocationSpoofDetector.hasSensorAnomaly(
          _fix(altitude: 0, speed: 0, heading: 0, accuracy: 0.5),
        ),
        isTrue,
      );
    });

    test('a stationary indoor fix with real accuracy is not an anomaly', () {
      expect(
        LocationSpoofDetector.hasSensorAnomaly(
          _fix(altitude: 0, speed: 0, heading: 0, accuracy: 40),
        ),
        isFalse,
      );
    });

    test('a missing accuracy is not treated as evidence', () {
      expect(
        LocationSpoofDetector.hasSensorAnomaly(
          _fix(accuracy: null, altitude: 0, speed: 0, heading: 0),
        ),
        isFalse,
      );
    });
  });

  group('detection', () {
    test('a clean device on a clean fix reports none', () async {
      _mockNative(_cleanNative);
      final report = await LocationSpoofDetector(channel: _channel).detect(_fix());

      expect(report.confidence, SpoofConfidence.none);
      expect(report.signals, isEmpty);
      expect(report.blocked(), isFalse);
    });

    test('the OS mock flag alone blocks the fix', () async {
      _mockNative(_cleanNative);
      final report = await LocationSpoofDetector(channel: _channel)
          .detect(_fix(isMocked: true));

      expect(report.confidence, SpoofConfidence.high);
      expect(report.signals, contains(SpoofSignal.mockProviderFlag));
      expect(report.blocked(), isTrue);
    });

    test('an active mock provider blocks even when the flag is clear', () async {
      // The rooted-device case: isMocked has been suppressed, so the fix looks
      // genuine — the environment check is what catches it.
      _mockNative({
        ..._cleanNative,
        'mockLocationApps': ['com.lexa.fakegps'],
      });
      final report = await LocationSpoofDetector(channel: _channel).detect(_fix());

      expect(report.confidence, SpoofConfidence.high);
      expect(report.mockLocationApps, ['com.lexa.fakegps']);
      expect(report.blocked(), isTrue);
    });

    test('an installed-but-idle spoofer warns without blocking', () async {
      _mockNative({
        ..._cleanNative,
        'spoofAppsFound': ['com.lexa.fakegps'],
      });
      final report = await LocationSpoofDetector(channel: _channel).detect(_fix());

      expect(report.confidence, SpoofConfidence.medium);
      expect(report.blocked(), isFalse);
      expect(report.blocked(strict: true), isTrue);
    });

    test('a missing native channel degrades to the Dart-side signals', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
        throw MissingPluginException('no handler');
      });

      final detector = LocationSpoofDetector(channel: _channel);
      expect((await detector.detect(_fix())).confidence, SpoofConfidence.none);
      // The mock flag still stands without the platform's help.
      expect(
        (await detector.detect(_fix(isMocked: true))).confidence,
        SpoofConfidence.high,
      );
    });

    test('an ordinary device with developer options on is not accused', () async {
      // The everyday case on a test or engineering device. It must stay silent:
      // `low` is never surfaced, and never blocks.
      _mockNative({
        ..._cleanNative,
        'developerOptionsEnabled': true,
        // Preinstalled apps declaring the legacy permission are commonplace.
        'mockPermissionApps': ['com.oem.someservice'],
      });
      final report = await LocationSpoofDetector(channel: _channel).detect(_fix());

      expect(report.confidence, SpoofConfidence.low);
      expect(report.blocked(), isFalse);
      expect(report.blocked(strict: true), isFalse);
    });

    test('a native failure never takes location reporting down', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
        throw PlatformException(code: 'SPOOF_INSPECT_ERROR');
      });

      final report = await LocationSpoofDetector(channel: _channel).detect(_fix());
      expect(report.confidence, SpoofConfidence.none);
    });
  });

  group('impossible displacement', () {
    test('Delhi to Mumbai in two minutes is refused', () async {
      _mockNative(_cleanNative);
      final detector = LocationSpoofDetector(channel: _channel);

      final start = DateTime(2026, 7, 27, 10);
      final first = await detector.detect(_fix(at: start));
      expect(first.confidence, SpoofConfidence.none);

      final jumped = await detector.detect(
        _fix(
          latitude: 19.0760,
          longitude: 72.8777,
          at: start.add(const Duration(minutes: 2)),
        ),
      );

      expect(jumped.confidence, SpoofConfidence.high);
      expect(jumped.signals, contains(SpoofSignal.impossibleDisplacement));
      expect(jumped.impossibleSpeedMps, greaterThan(350));
    });

    test('ordinary driving is not a teleport', () async {
      _mockNative(_cleanNative);
      final detector = LocationSpoofDetector(channel: _channel);

      final start = DateTime(2026, 7, 27, 10);
      await detector.detect(_fix(at: start));

      // ~2.2 km north in five minutes.
      final moved = await detector.detect(
        _fix(latitude: 28.6339, at: start.add(const Duration(minutes: 5))),
      );

      expect(moved.confidence, SpoofConfidence.none);
    });

    test('a long gap is treated as travel, not as a jump', () async {
      _mockNative(_cleanNative);
      final detector = LocationSpoofDetector(channel: _channel);

      final start = DateTime(2026, 7, 27, 10);
      await detector.detect(_fix(at: start));

      // A flight's worth of distance, and a flight's worth of time.
      final flown = await detector.detect(
        _fix(
          latitude: 19.0760,
          longitude: 72.8777,
          at: start.add(const Duration(hours: 2)),
        ),
      );

      expect(flown.confidence, SpoofConfidence.none);
    });

    test('a rejected fix does not become the next baseline', () async {
      _mockNative(_cleanNative);
      final detector = LocationSpoofDetector(channel: _channel);

      final start = DateTime(2026, 7, 27, 10);
      await detector.detect(_fix(at: start));

      // Spoofed to Mumbai — rejected, so it must not be remembered.
      await detector.detect(
        _fix(
          isMocked: true,
          latitude: 19.0760,
          longitude: 72.8777,
          at: start.add(const Duration(minutes: 1)),
        ),
      );

      // The real device never moved; the next genuine fix must come back clean
      // rather than looking like a jump away from the spoofed position.
      final back = await detector.detect(
        _fix(at: start.add(const Duration(minutes: 2))),
      );
      expect(back.confidence, SpoofConfidence.none);
    });

    test('a coarse fix is never compared against', () async {
      _mockNative(_cleanNative);
      final detector = LocationSpoofDetector(channel: _channel);

      final start = DateTime(2026, 7, 27, 10);
      // A cell-tower fix, kilometres wide.
      await detector.detect(_fix(accuracy: 3000, at: start));

      // The GPS lock that follows lands 8 km away — real movement of the error
      // bar, not of the device.
      final locked = await detector.detect(
        _fix(latitude: 28.6859, at: start.add(const Duration(seconds: 30))),
      );

      expect(locked.confidence, SpoofConfidence.none);
    });

    test('two fixes seconds apart are not compared', () async {
      _mockNative(_cleanNative);
      final detector = LocationSpoofDetector(channel: _channel);

      final start = DateTime(2026, 7, 27, 10);
      await detector.detect(_fix(at: start));

      final burst = await detector.detect(
        _fix(latitude: 28.6339, at: start.add(const Duration(seconds: 2))),
      );

      expect(burst.confidence, SpoofConfidence.none);
    });

    test('distance is measured on the great circle', () {
      // Delhi → Mumbai is ~1150 km.
      final metres = LocationSpoofDetector.distanceMetres(
        28.6139,
        77.2090,
        19.0760,
        72.8777,
      );
      expect(metres, closeTo(1150000, 25000));
    });
  });

  group('telemetry payload', () {
    final service = PayloadService(AppConfig.defaults());

    test('a refused fix is posted as evidence with no coordinates', () {
      const report = SpoofReport(
        confidence: SpoofConfidence.high,
        signals: {SpoofSignal.mockProviderFlag},
        isMocked: true,
      );

      final payload = service.buildPayload(
        geo: null,
        locationStatus: LocationPermissionStatus.spoofDetected,
        spoofReport: report,
      );

      expect(payload.containsKey('geoData'), isFalse);
      expect(payload['locationStatus'], 'spoof_detected');
      final json = payload['spoofReport']! as Map<String, dynamic>;
      expect(json['confidence'], 'high');
      expect(json['signals'], ['mockProviderFlag']);
      expect(json['isMocked'], isTrue);
    });

    test('a warned-but-accepted fix carries both the fix and the report', () {
      const report = SpoofReport(
        confidence: SpoofConfidence.medium,
        signals: {SpoofSignal.knownSpooferInstalled},
        spoofAppsFound: ['com.lexa.fakegps'],
      );

      final payload = service.buildPayload(
        geo: GeoData(
          latitude: 28.6139,
          longitude: 77.2090,
          accuracy: 8.5,
          isMocked: false,
          locationTimestamp: DateTime.utc(2026, 7, 27, 10),
          spoofReport: report,
        ),
        locationStatus: LocationPermissionStatus.granted,
      );

      expect(payload['locationStatus'], 'granted');
      expect((payload['geoData']! as Map)['latitude'], 28.6139);
      final json = payload['spoofReport']! as Map<String, dynamic>;
      expect(json['confidence'], 'medium');
      expect(json['spoofAppsFound'], ['com.lexa.fakegps']);
    });

    test('a clean fix adds no spoof section', () {
      final payload = service.buildPayload(
        geo: GeoData(
          latitude: 28.6139,
          longitude: 77.2090,
          isMocked: false,
          locationTimestamp: DateTime.utc(2026, 7, 27, 10),
        ),
        locationStatus: LocationPermissionStatus.granted,
      );

      expect(payload.containsKey('spoofReport'), isFalse);
    });
  });

  group('managed configuration', () {
    test('extra spoof packages are parsed from a comma-separated string', () {
      final config = AppConfig.fromMdmMap({
        'spoof_app_packages': 'com.example.fake , com.example.mock,',
        'strict_spoof_blocking': true,
      });

      expect(config.spoofAppPackages, ['com.example.fake', 'com.example.mock']);
      expect(config.strictSpoofBlocking, isTrue);
    });

    test('extra packages are parsed from a list restriction too', () {
      final config = AppConfig.fromMdmMap({
        'spoof_app_packages': ['com.example.fake'],
      });

      expect(config.spoofAppPackages, ['com.example.fake']);
      expect(config.strictSpoofBlocking, isFalse);
    });

    test('the watchlist extends the built-in list, never replaces it', () async {
      List<String>? sent;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, (call) async {
        sent = ((call.arguments as Map)['packages'] as List)
            .map((p) => p.toString())
            .toList();
        return _cleanNative;
      });

      await LocationSpoofDetector(
        channel: _channel,
        extraPackages: const ['com.example.newspoofer'],
      ).detect(_fix());

      expect(sent, contains('com.example.newspoofer'));
      expect(sent, containsAll(LocationSpoofDetector.defaultSpoofPackages));
    });
  });

  group('location grant', () {
    test('the two grants are distinct on the wire', () {
      expect(LocationPermissionStatus.granted.wireName, 'granted');
      expect(
        LocationPermissionStatus.grantedForegroundOnly.wireName,
        'granted_foreground_only',
      );
    });

    test('both grants are worth asking for a fix under', () {
      expect(LocationPermissionStatus.granted.canAttemptFix, isTrue);
      expect(
        LocationPermissionStatus.grantedForegroundOnly.canAttemptFix,
        isTrue,
      );
      expect(LocationPermissionStatus.denied.canAttemptFix, isFalse);
      expect(LocationPermissionStatus.serviceDisabled.canAttemptFix, isFalse);
      expect(LocationPermissionStatus.notDetermined.canAttemptFix, isFalse);
    });

    test('only the background grant survives a reboot', () {
      expect(LocationPermissionStatus.granted.survivesReboot, isTrue);

      // The whole point of the split: a boot-started foreground service gets
      // no while-in-use location, so this device reports in with no
      // coordinates and must not be counted as tracking.
      expect(
        LocationPermissionStatus.grantedForegroundOnly.survivesReboot,
        isFalse,
      );
    });

    test('a foreground-only fix is posted as such, not as granted', () {
      final payload = PayloadService(AppConfig.defaults()).buildPayload(
        geo: GeoData(
          latitude: 28.6139,
          longitude: 77.2090,
          isMocked: false,
          locationTimestamp: DateTime.utc(2026, 7, 27, 10),
        ),
        locationStatus: LocationPermissionStatus.grantedForegroundOnly,
      );

      expect(payload['locationStatus'], 'granted_foreground_only');
      expect((payload['geoData']! as Map)['latitude'], 28.6139);
    });
  });
}
