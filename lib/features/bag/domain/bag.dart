import 'bag_category.dart';

/// İndirimli sürpriz paket.
class Bag {
  const Bag({
    required this.id,
    required this.businessId,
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
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.rating,
    required this.reviewCount,
  });

  /// Ücretsiz iptal, teslim başlangıcından bu kadar öncesine kadar yapılabilir.
  static const freeCancellationWindow = Duration(hours: 2);

  /// Rezervasyon, teslim bitişinden bu kadar öncesine kadar açıktır.
  static const reservationCutoff = Duration(minutes: 30);

  final String id;

  /// Paketi satan işletme (kişi başı günlük sınır işletme bazında sayılır).
  final String businessId;
  final String businessName;

  /// İşletmenin yazdığı genel açıklama; içerik sürprizdir.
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

  /// İşletme adresi.
  final String address;
  final double latitude;
  final double longitude;

  /// İşletmenin ortalama puanı (1-5).
  final double rating;
  final int reviewCount;

  /// Ücretsiz iptalin son anı: teslim başlangıcından 2 saat önce.
  DateTime get cancellationDeadline =>
      pickupStart.subtract(freeCancellationWindow);

  /// Rezervasyonun son anı: teslim bitişinden 30 dakika önce.
  DateTime get reservationDeadline => pickupEnd.subtract(reservationCutoff);

  bool get isSoldOut => remainingCount <= 0;

  bool canCancelForFree(DateTime now) => now.isBefore(cancellationDeadline);

  bool isReservationOpen(DateTime now) => now.isBefore(reservationDeadline);

  bool canReserve(DateTime now) => !isSoldOut && isReservationOpen(now);

  /// Kalan adedi değişmiş kopya.
  Bag withRemainingCount(int count) => Bag(
    id: id,
    businessId: businessId,
    businessName: businessName,
    description: description,
    category: category,
    pickupStart: pickupStart,
    pickupEnd: pickupEnd,
    distanceKm: distanceKm,
    originalPrice: originalPrice,
    price: price,
    remainingCount: count,
    createdAt: createdAt,
    address: address,
    latitude: latitude,
    longitude: longitude,
    rating: rating,
    reviewCount: reviewCount,
  );
}
