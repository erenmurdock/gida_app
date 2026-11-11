import '../../bag/domain/bag_category.dart';
import '../../../core/utils/turkey_time.dart';
import '../domain/business.dart';

/// Örnek işletmeler (Kadıköy), [now]'a göre. Mock paketler bunlara
/// `businessId` ile bağlıdır. Koordinatlar `GeoPoint.moda`'ya göre ayarlıdır;
/// "Kadıköy Simitçisi"nin bugün paketi yoktur.
///
/// "Moda Fırını" 12 gün önce onaylandı (komisyonsuz dönemi sürüyor); mock
/// kullanıcı onun sahibidir. Diğerleri aylar önce katıldı ve %15 komisyon
/// öder.
List<Business> seedMockBusinesses(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final modaJoined = today.subtract(const Duration(days: 12));
  final longAgo = DateTime(today.year, today.month - 6, 1);
  DateTime oneMonthAfter(DateTime d) => DateTime(d.year, d.month + 1, d.day);

  Business seed({
    required String id,
    required String name,
    required BagCategory category,
    required String address,
    required double latitude,
    required double longitude,
    required double rating,
    required int reviewCount,
  }) {
    final joined = id == 'biz-1' ? modaJoined : longAgo;
    return Business(
      id: id,
      name: name,
      category: category,
      address: address,
      latitude: latitude,
      longitude: longitude,
      rating: rating,
      reviewCount: reviewCount,
      createdAt: joined,
      freeUntil: oneMonthAfter(joined),
      commissionRate: 0.15,
      ownerName: id == 'biz-1' ? 'Deniz Kaya' : 'İşletme Yetkilisi',
      taxNumber: '1234567890',
      iban: 'TR330006100519786457841326',
    );
  }

  return [
    seed(
      id: 'biz-1',
      name: 'Moda Fırını',
      category: BagCategory.firin,
      address: 'Moda Caddesi, Kadıköy',
      latitude: 40.98162,
      longitude: 29.02537,
      rating: 4.7,
      reviewCount: 128,
    ),
    seed(
      id: 'biz-2',
      name: 'Bahariye Pastanesi',
      category: BagCategory.pastane,
      address: 'Bahariye Caddesi, Kadıköy',
      latitude: 40.987698,
      longitude: 29.033191,
      rating: 4.8,
      reviewCount: 214,
    ),
    seed(
      id: 'biz-3',
      name: 'Caferağa Lokantası',
      category: BagCategory.restoran,
      address: 'Caferağa Mahallesi, Kadıköy',
      latitude: 40.992009,
      longitude: 29.021638,
      rating: 4.5,
      reviewCount: 86,
    ),
    seed(
      id: 'biz-4',
      name: 'Yeldeğirmeni Şarküteri',
      category: BagCategory.market,
      address: 'Karakolhane Caddesi, Yeldeğirmeni',
      latitude: 40.996514,
      longitude: 29.02969,
      rating: 4.6,
      reviewCount: 57,
    ),
    seed(
      id: 'biz-5',
      name: 'Kadife Sokak Kahvecisi',
      category: BagCategory.kafe,
      address: 'Kadife Sokak, Kadıköy',
      latitude: 40.990452,
      longitude: 29.03117,
      rating: 4.4,
      reviewCount: 92,
    ),
    seed(
      id: 'biz-6',
      name: 'Altıyol Börekçisi',
      category: BagCategory.firin,
      address: 'Altıyol, Kadıköy',
      latitude: 40.991995,
      longitude: 29.036267,
      rating: 4.3,
      reviewCount: 143,
    ),
    seed(
      id: 'biz-7',
      name: 'Rıhtım Ocakbaşı',
      category: BagCategory.restoran,
      address: 'Rıhtım Caddesi, Kadıköy',
      latitude: 40.998521,
      longitude: 29.020479,
      rating: 4.6,
      reviewCount: 301,
    ),
    seed(
      id: 'biz-8',
      name: 'Moda Manav & Market',
      category: BagCategory.market,
      address: 'Moda Caddesi, Kadıköy',
      latitude: 40.980572,
      longitude: 29.028034,
      rating: 4.2,
      reviewCount: 39,
    ),
    seed(
      id: 'biz-9',
      name: 'Kadıköy Simitçisi',
      category: BagCategory.firin,
      address: 'Söğütlüçeşme Caddesi, Kadıköy',
      latitude: 40.986717,
      longitude: 29.039906,
      rating: 4.8,
      reviewCount: 76,
    ),
  ];
}

/// Uygulama açılışına göre örnek işletmeler (yalnızca ad, adres gibi sabit
/// bilgiler için; güncel durum `MockBusinessRepository`'dedir).
final mockBusinesses = seedMockBusinesses(turkeyNow());

Business mockBusinessById(String id) =>
    mockBusinesses.firstWhere((business) => business.id == id);
