// Data transfer object for the geolocation section of the JSON payload.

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
  });

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'altitude': altitude,
        'speed': speed,
        'heading': heading,
        'speed_accuracy': speedAccuracy,
        'is_mocked': isMocked,
      };
}
