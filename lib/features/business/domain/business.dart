import '../../../core/utils/geo.dart';
import '../../bag/domain/bag_category.dart';

/// İşletmenin onay durumu. [dbValue], `businesses.durum` sütunundaki değerdir.
enum BusinessStatus {
  beklemede('beklemede'),
  onaylandi('onaylandi'),
  reddedildi('reddedildi');

  const BusinessStatus(this.dbValue);

  final String dbValue;
}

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
    required this.createdAt,
    this.status = BusinessStatus.onaylandi,
    this.commissionRate = 0,
    this.freeUntil,
    this.ownerName,
    this.taxNumber,
    this.iban,
  });

  /// Yeni işletmenin komisyon oranı (`businesses.commission_rate` şema
  /// varsayılanı); onay bunu değiştirmez.
  static const defaultCommissionRate = 0.15;

  final String id;
  final String name;
  final BagCategory category;
  final String address;
  final double latitude;
  final double longitude;

  /// Ortalama puan (1-5). Yeni işletmede 0.
  final double rating;
  final int reviewCount;

  final BusinessStatus status;

  /// Ücretsiz dönemden sonra satış başına alınan komisyon (0.15 = %15).
  final double commissionRate;

  /// Ücretsiz (komisyonsuz) dönemin bitişi: onay tarihi + 1 ay. Onaylanmamış
  /// işletmede `null`.
  final DateTime? freeUntil;
  final DateTime createdAt;

  /// Yetkili ad soyad, vergi kimlik no ve IBAN. Yalnızca işletme üyelerine
  /// döner (RLS); müşteri tarafındaki sorgularda `null`.
  final String? ownerName;
  final String? taxNumber;
  final String? iban;

  GeoPoint get location => GeoPoint(latitude, longitude);

  bool get isApproved => status == BusinessStatus.onaylandi;

  bool isInFreePeriod(DateTime now) =>
      freeUntil != null && now.isBefore(freeUntil!);

  /// Şu an yeni bir siparişe kopyalanacak komisyon oranı.
  double effectiveCommissionRate(DateTime now) =>
      isInFreePeriod(now) ? 0 : commissionRate;

  /// Komisyonsuz dönemde kalan gün (bugün dahil, yukarı yuvarlanır);
  /// dönem bittiyse veya yoksa 0.
  int freeDaysLeft(DateTime now) {
    final until = freeUntil;
    if (until == null || !now.isBefore(until)) return 0;
    return (until.difference(now).inMinutes / Duration.minutesPerDay).ceil();
  }

  Business copyWith({
    BusinessStatus? status,
    double? commissionRate,
    DateTime? freeUntil,
  }) => Business(
    id: id,
    name: name,
    category: category,
    address: address,
    latitude: latitude,
    longitude: longitude,
    rating: rating,
    reviewCount: reviewCount,
    createdAt: createdAt,
    status: status ?? this.status,
    commissionRate: commissionRate ?? this.commissionRate,
    freeUntil: freeUntil ?? this.freeUntil,
    ownerName: ownerName,
    taxNumber: taxNumber,
    iban: iban,
  );
}
