import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How sure we are that the fix in hand is not real.
///
/// A boolean would be dishonest: "a spoofing app is installed" and "the OS told
/// us this fix came from a mock provider" are not the same claim, and the app
/// must not withhold someone's location on the strength of the weaker one.
enum SpoofConfidence {
  /// Every signal clean.
  none,

  /// Context that makes spoofing easier, but no evidence of it — developer
  /// options on, or a sensor reading that is merely odd.
  low,

  /// A spoofing capability is present on the device but not observably in use.
  medium,

  /// The fix is not trustworthy. Either the OS flagged it, a mock provider is
  /// actively selected, or the position moved in a way physics does not allow.
  high,
}

/// Which signal fired. Rendered to the user in plain language, and sent to the
/// backend so an admin can see *why* a device was flagged.
enum SpoofSignal {
  /// `Location.isFromMockProvider()` — the OS itself says this was injected.
  mockProviderFlag,

  /// An app is currently selected as the system mock location provider.
  mockLocationAppActive,

  /// Pre-Marshmallow "Allow mock locations" developer setting is on.
  legacyMockSetting,

  /// A known GPS spoofing app is installed.
  knownSpooferInstalled,

  /// Some app declares `ACCESS_MOCK_LOCATION`.
  mockPermissionHolder,

  /// Altitude/accuracy/speed combination real GNSS hardware does not produce.
  sensorAnomaly,

  /// The device moved further between two fixes than anything can travel.
  impossibleDisplacement,

  /// Developer options are enabled. Context only, never conclusive.
  developerOptions,
}

/// The result of one detection pass.
@immutable
class SpoofReport {
  const SpoofReport({
    required this.confidence,
    required this.signals,
    this.isMocked = false,
    this.spoofAppsFound = const [],
    this.mockLocationApps = const [],
    this.mockPermissionApps = const [],
    this.developerOptionsEnabled = false,
    this.impossibleSpeedMps,
    this.checkedAt,
  });

  final SpoofConfidence confidence;
  final Set<SpoofSignal> signals;

  /// Signal 1 — the OS mock-provider flag on this fix.
  final bool isMocked;

  /// Signal 3 — watchlisted spoofing apps found installed.
  final List<String> spoofAppsFound;

  /// Signal 2 — packages currently allowed to inject mock locations.
  final List<String> mockLocationApps;

  /// Signal 2b — packages merely declaring `ACCESS_MOCK_LOCATION`.
  final List<String> mockPermissionApps;

  final bool developerOptionsEnabled;

  /// Signal 5 — implied speed between the last two fixes, when it exceeded
  /// what any vehicle can do.
  final double? impossibleSpeedMps;

  final DateTime? checkedAt;

  /// Whether this fix must not be treated as a real location.
  ///
  /// [strict] lowers the bar to [SpoofConfidence.medium], so an EMM that wants
  /// zero tolerance can refuse fixes from any device with spoofing software on
  /// it, not just devices caught using it.
  bool blocked({bool strict = false}) =>
      confidence == SpoofConfidence.high ||
      (strict && confidence == SpoofConfidence.medium);

  Map<String, dynamic> toJson() => {
        'confidence': confidence.name,
        'signals': signals.map((s) => s.name).toList(),
        'isMocked': isMocked,
        if (spoofAppsFound.isNotEmpty) 'spoofAppsFound': spoofAppsFound,
        if (mockLocationApps.isNotEmpty) 'mockLocationApps': mockLocationApps,
        if (mockPermissionApps.isNotEmpty)
          'mockPermissionApps': mockPermissionApps,
        'developerOptionsEnabled': developerOptionsEnabled,
        if (impossibleSpeedMps != null)
          'impossibleSpeedMps': double.parse(
            impossibleSpeedMps!.toStringAsFixed(1),
          ),
        if (checkedAt != null) 'checkedAt': checkedAt!.toUtc().toIso8601String(),
      };

  @override
  String toString() => 'SpoofReport(${confidence.name}, '
      '${signals.map((s) => s.name).join("+")})';
}

/// The observations one detection pass is scored from.
@immutable
class SpoofObservation {
  const SpoofObservation({
    required this.isMocked,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.accuracy,
    this.altitude,
    this.speed,
    this.heading,
  });

  final bool isMocked;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double? accuracy;
  final double? altitude;
  final double? speed;
  final double? heading;
}

/// Aggregates every available spoof signal into a [SpoofReport].
///
/// No single signal is trusted on its own. `isMocked` is the strongest but the
/// most defeatable — a rooted device can clear it — so the detector also asks
/// the platform what spoofing software is present and active, and independently
/// checks the fix against the previous one for movement no vehicle could make.
/// A hook that hides the mock flag still has to defeat all of those.
class LocationSpoofDetector {
  /// [extraPackages] are appended to [defaultSpoofPackages] — the EMM extends
  /// the watchlist, it never replaces it, so a managed config can't be used to
  /// switch detection off.
  LocationSpoofDetector({
    List<String> extraPackages = const [],
    @visibleForTesting MethodChannel? channel,
  })  : _channel = channel ?? const MethodChannel(_channelName),
        _watchlist = <String>{...defaultSpoofPackages, ...extraPackages}
            .toList(growable: false);

  static const String _channelName = 'com.cdot.guard_device_track/location_spoof';

  final MethodChannel _channel;
  final List<String> _watchlist;

  /// The most recent report, for screens that did not acquire the fix
  /// themselves (Home shows it as a briefing action).
  static final ValueNotifier<SpoofReport?> latest =
      ValueNotifier<SpoofReport?>(null);

  /// Last fix we were willing to believe, for the displacement check.
  static _Fix? _lastTrustedFix;

  /// Faster than an airliner (~250 m/s) with room to spare, so a genuine flight
  /// never trips it but a jump across the country between two fixes does.
  static const double _maxPlausibleSpeedMps = 350;

  /// Below this the timing noise between two fixes dominates the ratio.
  static const double _minDisplacementM = 1000;

  /// Both fixes must be at least this precise before the distance between them
  /// says anything about how far the device actually moved.
  static const double _maxComparableAccuracyM = 100;

  /// Two fixes seconds apart make the implied speed hostage to timestamp jitter.
  static const Duration _minComparableGap = Duration(seconds: 5);

  /// Beyond this gap a large displacement is ordinary travel, not a teleport.
  static const Duration _maxComparableGap = Duration(minutes: 10);

  /// Well-known GPS spoofing packages. Extendable at runtime through the
  /// `spoof_app_packages` managed configuration, so the EMM can answer a new
  /// spoofing app without shipping an app update.
  ///
  /// Mirrored by the `<queries>` block in the app's AndroidManifest.
  static const List<String> defaultSpoofPackages = [
    'com.lexa.fakegps',
    'com.incorporateapps.fakegps.fre',
    'com.incorporateapps.fakegps',
    'com.blogspot.newapphorizons.fakegps',
    'com.theappninjas.fakegpsjoystick',
    'com.rosteam.gpsemulator',
    'com.fakegps.mock',
    'com.gsmartstudio.fakegps',
    'com.evezzon.fakegps',
    'com.fake.gps.location.changer',
    'com.hola.gpslocation',
    'com.just4funtools.fakegpslocationprofessional',
    'com.lkr.fakelocation',
    'com.app.fakegps',
    'ru.gavrikov.mocklocations',
    'com.txy.androidfakelocation',
  ];

  /// Runs every check and scores the result.
  ///
  /// Never throws: a detector that fails closed would take location reporting
  /// down with it, and one that throws mid-sync would stop telemetry entirely.
  /// A failed native call simply drops those signals — the Dart-side ones
  /// (mock flag, sensor anomaly, displacement) still stand.
  Future<SpoofReport> detect(SpoofObservation fix) async {
    final native = await _inspectEnvironment();

    final signals = <SpoofSignal>{};

    if (fix.isMocked) signals.add(SpoofSignal.mockProviderFlag);

    final mockLocationApps = _stringList(native['mockLocationApps']);
    if (mockLocationApps.isNotEmpty) {
      signals.add(SpoofSignal.mockLocationAppActive);
    }

    if (native['legacyMockSettingEnabled'] == true) {
      signals.add(SpoofSignal.legacyMockSetting);
    }

    final spoofAppsFound = _stringList(native['spoofAppsFound']);
    if (spoofAppsFound.isNotEmpty) {
      signals.add(SpoofSignal.knownSpooferInstalled);
    }

    final mockPermissionApps = _stringList(native['mockPermissionApps']);
    if (mockPermissionApps.isNotEmpty) {
      signals.add(SpoofSignal.mockPermissionHolder);
    }

    final developerOptions = native['developerOptionsEnabled'] == true;
    if (developerOptions) signals.add(SpoofSignal.developerOptions);

    if (hasSensorAnomaly(fix)) signals.add(SpoofSignal.sensorAnomaly);

    final impossibleSpeed = _implausibleSpeed(fix);
    if (impossibleSpeed != null) {
      signals.add(SpoofSignal.impossibleDisplacement);
    }

    final report = SpoofReport(
      confidence: scoreSignals(signals),
      signals: signals,
      isMocked: fix.isMocked,
      spoofAppsFound: spoofAppsFound,
      mockLocationApps: mockLocationApps,
      mockPermissionApps: mockPermissionApps,
      developerOptionsEnabled: developerOptions,
      impossibleSpeedMps: impossibleSpeed,
      checkedAt: DateTime.now(),
    );

    // Only fixes we believe become the baseline for the next displacement
    // check — otherwise one accepted spoof would make every later real fix
    // look like a teleport away from it.
    if (report.confidence != SpoofConfidence.high) {
      _lastTrustedFix =
          _Fix(fix.latitude, fix.longitude, fix.timestamp, fix.accuracy);
    }

    if (report.confidence != SpoofConfidence.none) {
      debugPrint('[SpoofDetect] $report');
    }
    latest.value = report;
    return report;
  }

  /// Scores the collected [signals].
  ///
  /// Only signals that show spoofing **in use** can block a fix. Everything
  /// else is reported and left alone: a wrong "your location is fake" verdict
  /// costs a real user their location reporting entirely, so the bar for it is
  /// evidence, not opportunity.
  ///
  /// * **high** — the OS flagged the fix, a mock provider the user installed is
  ///   live, or the device teleported.
  /// * **medium** — a known spoofing app is installed but idle. Warns; the EMM
  ///   can escalate this to a block with `strict_spoof_blocking`.
  /// * **low** — context only, never shown to the user: developer options,
  ///   an odd sensor reading, or an app holding the legacy mock permission.
  ///   None of these mean anything on their own, and combining weak signals to
  ///   manufacture a strong one is how false accusations happen.
  @visibleForTesting
  static SpoofConfidence scoreSignals(Set<SpoofSignal> signals) {
    const conclusive = {
      SpoofSignal.mockProviderFlag,
      SpoofSignal.mockLocationAppActive,
      SpoofSignal.legacyMockSetting,
      SpoofSignal.impossibleDisplacement,
    };
    if (signals.any(conclusive.contains)) return SpoofConfidence.high;

    if (signals.contains(SpoofSignal.knownSpooferInstalled)) {
      return SpoofConfidence.medium;
    }

    const context = {
      SpoofSignal.mockPermissionHolder,
      SpoofSignal.sensorAnomaly,
      SpoofSignal.developerOptions,
    };
    if (signals.any(context.contains)) return SpoofConfidence.low;

    return SpoofConfidence.none;
  }

  /// A reading real GNSS hardware does not produce: latitude and longitude
  /// filled in and every other field left at exactly zero, which is what a
  /// fake-GPS app that only sets coordinates looks like.
  ///
  /// Zero accuracy on its own is *not* enough. Network and fused-provider fixes
  /// legitimately report 0 on several devices, and treating that as evidence
  /// flagged ordinary indoor use.
  @visibleForTesting
  static bool hasSensorAnomaly(SpoofObservation fix) {
    final accuracy = fix.accuracy;
    if (accuracy == null || accuracy > 1) return false;
    return fix.altitude == 0 && fix.speed == 0 && fix.heading == 0;
  }

  /// Implied ground speed since the last trusted fix, when it exceeds
  /// [_maxPlausibleSpeedMps]. Null when the movement is possible, or when
  /// there is nothing trustworthy enough to compare against.
  ///
  /// Two fixes only get compared when both are precise. A cell-tower fix can
  /// land kilometres from the truth, so the GPS lock that follows it looks like
  /// a jump — and the device would be accused of spoofing for doing nothing but
  /// acquiring a better signal.
  double? _implausibleSpeed(SpoofObservation fix) {
    final previous = _lastTrustedFix;
    if (previous == null) return null;

    final previousAccuracy = previous.accuracy;
    final accuracy = fix.accuracy;
    if (previousAccuracy == null || previousAccuracy > _maxComparableAccuracyM) {
      return null;
    }
    if (accuracy == null || accuracy > _maxComparableAccuracyM) return null;

    final elapsed = fix.timestamp.difference(previous.at);
    // A clock that ran backwards is its own problem; don't infer speed from it.
    if (elapsed < _minComparableGap || elapsed > _maxComparableGap) return null;

    final metres = distanceMetres(
      previous.latitude,
      previous.longitude,
      fix.latitude,
      fix.longitude,
    );
    // The displacement has to clear the error bars of both fixes before it
    // counts as movement at all.
    if (metres < _minDisplacementM ||
        metres < (previousAccuracy + accuracy) * 2) {
      return null;
    }

    final speed = metres / (elapsed.inMilliseconds / 1000);
    return speed > _maxPlausibleSpeedMps ? speed : null;
  }

  Future<Map<Object?, Object?>> _inspectEnvironment() async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>(
        'inspectEnvironment',
        {'packages': _watchlist},
      );
      return result ?? const {};
    } on MissingPluginException {
      // iOS, or a build without the native handler.
      return const {};
    } on PlatformException catch (e) {
      debugPrint('[SpoofDetect] native inspection failed: ${e.message}');
      return const {};
    }
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const [];
    return value.whereType<Object>().map((e) => e.toString()).toList();
  }

  /// Great-circle distance in metres. Implemented here rather than pulled from
  /// the plugin so the displacement check stays unit-testable off-device.
  @visibleForTesting
  static double distanceMetres(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    double toRad(double deg) => deg * math.pi / 180;

    final dLat = toRad(lat2 - lat1);
    final dLon = toRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(toRad(lat1)) *
            math.cos(toRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return earthRadiusM * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }


  /// Drops the displacement baseline. Call when the session resets, and from
  /// tests that need a clean slate.
  @visibleForTesting
  static void resetHistory() {
    _lastTrustedFix = null;
    latest.value = null;
  }
}

class _Fix {
  const _Fix(this.latitude, this.longitude, this.at, this.accuracy);
  final double latitude;
  final double longitude;
  final DateTime at;

  /// Carried so the next comparison can tell real movement from a fix that was
  /// simply imprecise.
  final double? accuracy;
}
