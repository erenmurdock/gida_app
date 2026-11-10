import 'package:geolocator/geolocator.dart';

/// Enlem/boylam noktası.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  /// Konum izni verilmezse veya konum alınamazsa kullanılan varsayılan:
  /// Moda, Kadıköy.
  static const moda = GeoPoint(40.9850, 29.0270);

  final double latitude;
  final double longitude;

  /// Kuş uçuşu mesafe, km. Sunucuda bu iş PostGIS ile yapılır.
  double distanceKmTo(GeoPoint other) =>
      Geolocator.distanceBetween(
        latitude,
        longitude,
        other.latitude,
        other.longitude,
      ) /
      1000;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoPoint($latitude, $longitude)';
}
