import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../models/geo_payload.dart';
import 'location_spoof_detector.dart';

/// Permission states used by the Location screen state machine.
enum LocationPermissionStatus {
  notDetermined,
  granted,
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
  Future<LocationPermissionStatus> requestPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return LocationPermissionStatus.serviceDisabled;

    final permission = await Geolocator.requestPermission();
    return _mapPermission(permission);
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
      case LocationPermission.whileInUse:
        return LocationPermissionStatus.granted;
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
