import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Enlem/boylam noktası.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  /// Gerçek konum (geolocator) gelene kadar kullanılan sabit konum:
  /// Moda, Kadıköy.
  static const moda = GeoPoint(40.9850, 29.0270);

  final double latitude;
  final double longitude;

  static const _earthRadiusKm = 6371.0;

  /// Kuş uçuşu mesafe (haversine), km. Sunucuda bu iş PostGIS ile yapılır.
  double distanceKmTo(GeoPoint other) {
    double rad(double deg) => deg * pi / 180;
    final dLat = rad(other.latitude - latitude);
    final dLng = rad(other.longitude - longitude);
    final h =
        pow(sin(dLat / 2), 2) +
        cos(rad(latitude)) * cos(rad(other.latitude)) * pow(sin(dLng / 2), 2);
    return 2 * _earthRadiusKm * asin(sqrt(h));
  }
}

/// Kullanıcının konumu. geolocator eklenince bu provider gerçek konumu verir.
final userLocationProvider = Provider<GeoPoint>((ref) => GeoPoint.moda);
