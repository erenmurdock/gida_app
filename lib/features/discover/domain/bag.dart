import 'bag_category.dart';

/// İndirimli sürpriz paket.
class Bag {
  const Bag({
    required this.id,
    required this.businessName,
    required this.description,
    required this.category,
    required this.pickupStart,
    required this.pickupEnd,
    required this.distanceKm,
    required this.originalPrice,
    required this.price,
    required this.remainingCount,
    required this.createdAt,
  });

  final String id;
  final String businessName;
  final String description;
  final BagCategory category;
  final DateTime pickupStart;
  final DateTime pickupEnd;
  final double distanceKm;
  final double originalPrice;
  final double price;
  final int remainingCount;

  /// "Az önce eklendi" sıralaması için.
  final DateTime createdAt;
}
