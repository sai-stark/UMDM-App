// Data transfer object for the geolocation section of the JSON payload.

import '../services/location_spoof_detector.dart';

class GeoData {
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? altitude;
  final double? speed;
  final double? heading;
  final double? speedAccuracy;
  final bool isMocked;
  final DateTime locationTimestamp;
  final String? reversedAddress; // optional, from geocoding plugin

  /// Verdict of the multi-signal spoof detector for this fix.
  ///
  /// Not serialised here: the report describes the device's environment rather
  /// than the coordinates, and it matters most in the case where there are no
  /// coordinates to attach it to — a fix rejected as spoofed is never sent as
  /// `geoData`. [PayloadService.buildPayload] posts it as a top-level
  /// `spoofReport` instead, so the backend reads it from one place either way.
  final SpoofReport? spoofReport;

  const GeoData({
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.altitude,
    this.speed,
    this.heading,
    this.speedAccuracy,
    required this.isMocked,
    required this.locationTimestamp,
    this.reversedAddress,
    this.spoofReport,
  });

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'altitude': altitude,
        'speed': speed,
        'heading': heading,
        'speedAccuracy': speedAccuracy,
        'isMocked': isMocked,
      };
}
