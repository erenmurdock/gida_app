import '../../../core/utils/geo.dart';
import '../../bag/domain/bag_category.dart';

/// Paket satan işletme (fırın, pastane, restoran, market, kafe).
class Business {
  const Business({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.rating,
    required this.reviewCount,
  });

  final String id;
  final String name;
  final BagCategory category;
  final String address;
  final double latitude;
  final double longitude;

  /// Ortalama puan (1-5).
  final double rating;
  final int reviewCount;

  GeoPoint get location => GeoPoint(latitude, longitude);
}
