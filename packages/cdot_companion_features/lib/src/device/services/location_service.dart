import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../models/geo_payload.dart';
import 'location_spoof_detector.dart';

/// Permission states used by the Location screen state machine.
enum LocationPermissionStatus {
  notDetermined,

  /// "Allow all the time" — `ACCESS_BACKGROUND_LOCATION` is held.
  granted,

  /// "While using the app". Enough for a fix the user is watching, and not
  /// enough for the boot-started telemetry service: Android withholds
  /// while-in-use access from a foreground service that was started from the
  /// background, which is exactly what the `BOOT_COMPLETED` receiver does. A
  /// device in this state reports in on schedule and never has coordinates,
  /// so it is worth a wire name of its own rather than being filed as granted.
  grantedForegroundOnly,

  denied,
  deniedForever,
  serviceDisabled,

  /// A fix was acquired but refused: the spoof detector does not believe it.
  /// Never returned by [LocationService.checkStatus] — callers set it when they
  /// reject a fix, so the telemetry says why the coordinates are missing.
  spoofDetected,
}

extension LocationPermissionStatusWire on LocationPermissionStatus {
  /// Wire name sent as `locationStatus` in the telemetry payload, so
  /// the backend can tell "no fix because the user said no" apart from "no fix
  /// because the GPS hasn't locked on yet".
  String get wireName {
    switch (this) {
      case LocationPermissionStatus.notDetermined:
        return 'not_determined';
      case LocationPermissionStatus.granted:
        return 'granted';
      case LocationPermissionStatus.grantedForegroundOnly:
        return 'granted_foreground_only';
      case LocationPermissionStatus.denied:
        return 'denied';
      case LocationPermissionStatus.deniedForever:
        return 'denied_forever';
      case LocationPermissionStatus.serviceDisabled:
        return 'service_disabled';
      case LocationPermissionStatus.spoofDetected:
        return 'spoof_detected';
    }
  }

  /// Whether a fix is worth asking for at all. Both grants qualify: foreground
  /// access still works whenever the user is looking at the screen, and the
  /// tracking loop still tries, because the service may have been started by
  /// the UI rather than by boot.
  bool get canAttemptFix =>
      this == LocationPermissionStatus.granted ||
      this == LocationPermissionStatus.grantedForegroundOnly;

  /// Whether telemetry will survive a reboot. Only the background grant does.
  bool get survivesReboot => this == LocationPermissionStatus.granted;
}

/// Wraps geolocator to provide permission management and position acquisition.
class LocationService {
  LocationService({
    LocationSpoofDetector? spoofDetector,
    List<String> extraSpoofPackages = const [],
  }) : _spoofDetector = spoofDetector ??
            LocationSpoofDetector(extraPackages: extraSpoofPackages);

  final LocationSpoofDetector _spoofDetector;

  /// Check current permission + service status without requesting anything.
  Future<LocationPermissionStatus> checkStatus() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return LocationPermissionStatus.serviceDisabled;

    final permission = await Geolocator.checkPermission();
    return _mapPermission(permission);
  }

  /// Request permission from the user; returns updated status.
  ///
  /// Two steps, because Android will not do it in one. From Android 10 the
  /// foreground dialog cannot offer "Allow all the time" at all, so
  /// [Geolocator.requestPermission] tops out at while-in-use and the background
  /// grant has to be asked for separately, once the foreground one is in hand.
  Future<LocationPermissionStatus> requestPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return LocationPermissionStatus.serviceDisabled;

    final status = _mapPermission(await Geolocator.requestPermission());
    if (status != LocationPermissionStatus.grantedForegroundOnly) return status;

    return requestBackgroundPermission();
  }

  /// Asks for "Allow all the time" — the grant the boot-started tracking
  /// service needs.
  ///
  /// On a managed device this never reaches the user: `ACCESS_BACKGROUND_LOCATION`
  /// in the policy's `permissionGrants` is applied silently, and the recheck
  /// below already reads back [LocationPermissionStatus.granted]. The request is
  /// here for unmanaged installs and for devices whose policy has not landed.
  ///
  /// Android 11+ routes this to a Settings page rather than a dialog, so the
  /// answer may not arrive before this returns; the status is re-read on resume
  /// by the caller either way. Returns whatever the permission actually is now,
  /// never an assumption about what the user picked.
  Future<LocationPermissionStatus> requestBackgroundPermission() async {
    try {
      await ph.Permission.locationAlways.request();
    } catch (_) {
      // No background grant on this platform, or the request was dismissed.
      // The recheck below is the authority regardless.
    }
    return checkStatus();
  }

  /// Acquire the current position (throws [LocationServiceDisabledException]
  /// or [PermissionDeniedException] on failure).
  ///
  /// Every fix is run through [LocationSpoofDetector] before it is returned, so
  /// both the Location screen and the background tracking loop get the verdict
  /// without either having to remember to ask. The service does not decide what
  /// to do about a spoofed fix — callers hold the managed configuration that
  /// says how strict to be, and check `geo.spoofReport.blocked(...)`.
  ///
  /// Set [inForegroundService] when the caller is already running inside a
  /// location foreground service, as the background tracking isolate is.
  /// Geolocator would otherwise raise a second ongoing notification of its own
  /// for the duration of every fix, and the user would see two.
  Future<GeoData> getCurrentPosition({
    Duration timeout = const Duration(seconds: 10),
    bool enableGeocoding = false,
    bool detectSpoofing = true,
    bool inForegroundService = false,
  }) async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: timeout,
        foregroundNotificationConfig: inForegroundService
            ? null
            : const ForegroundNotificationConfig(
                notificationTitle: 'Secure Location Tracking Active',
                notificationText: 'CDOT MDM is monitoring device location in compliance with security guidelines.',
                enableWakeLock: true,
                setOngoing: true,
              ),
      ),
    );

    SpoofReport? report;
    if (detectSpoofing) {
      report = await _spoofDetector.detect(
        SpoofObservation(
          isMocked: position.isMocked,
          latitude: position.latitude,
          longitude: position.longitude,
          timestamp: position.timestamp,
          accuracy: position.accuracy,
          altitude: position.altitude,
          speed: position.speed,
          heading: position.heading,
        ),
      );
    }

    // Geocoding a fix we don't believe would put a fabricated street address in
    // front of the user, and spend a network round trip to do it.
    String? address;
    if (enableGeocoding && report?.confidence != SpoofConfidence.high) {
      address = await _reverseGeocode(position.latitude, position.longitude);
    }

    return GeoData(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      altitude: position.altitude,
      speed: position.speed,
      heading: position.heading,
      speedAccuracy: position.speedAccuracy,
      isMocked: position.isMocked,
      locationTimestamp: position.timestamp,
      reversedAddress: address,
      spoofReport: report,
    );
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  LocationPermissionStatus _mapPermission(LocationPermission p) {
    switch (p) {
      case LocationPermission.always:
        return LocationPermissionStatus.granted;
      case LocationPermission.whileInUse:
        return LocationPermissionStatus.grantedForegroundOnly;
      case LocationPermission.denied:
        return LocationPermissionStatus.denied;
      case LocationPermission.deniedForever:
        return LocationPermissionStatus.deniedForever;
      case LocationPermission.unableToDetermine:
        return LocationPermissionStatus.notDetermined;
    }
  }

  Future<String?> _reverseGeocode(double lat, double lon) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lon);
      if (placemarks.isEmpty) return null;
      final p = placemarks.first;
      final parts = [p.locality, p.administrativeArea, p.country]
          .where((s) => s != null && s.isNotEmpty)
          .toList();
      return parts.isEmpty ? null : parts.join(', ');
    } catch (_) {
      return null;
    }
  }
}
