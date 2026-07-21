import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../models/geo_payload.dart';

/// Permission states used by the Location screen state machine.
enum LocationPermissionStatus {
  notDetermined,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

extension LocationPermissionStatusWire on LocationPermissionStatus {
  /// snake_case name sent as `location_status` in the telemetry payload, so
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
    }
  }
}

/// Wraps geolocator to provide permission management and position acquisition.
class LocationService {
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
  Future<GeoData> getCurrentPosition({
    Duration timeout = const Duration(seconds: 10),
    bool enableGeocoding = false,
  }) async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: timeout,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Secure Location Tracking Active',
          notificationText: 'CDOT MDM is monitoring device location in compliance with security guidelines.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
    );

    String? address;
    if (enableGeocoding) {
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
