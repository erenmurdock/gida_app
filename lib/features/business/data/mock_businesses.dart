import '../../bag/domain/bag_category.dart';
import '../domain/business.dart';

/// Örnek işletmeler (Kadıköy). Mock paketler bunlara `businessId` ile bağlıdır.
/// Koordinatlar `GeoPoint.moda`'ya göre ayarlıdır; "Kadıköy Simitçisi"nin
/// bugün paketi yoktur.
const mockBusinesses = <Business>[
  Business(
    id: 'biz-1',
    name: 'Moda Fırını',
    category: BagCategory.firin,
    address: 'Moda Caddesi, Kadıköy',
    latitude: 40.98162,
    longitude: 29.02537,
    rating: 4.7,
    reviewCount: 128,
  ),
  Business(
    id: 'biz-2',
    name: 'Bahariye Pastanesi',
    category: BagCategory.pastane,
    address: 'Bahariye Caddesi, Kadıköy',
    latitude: 40.987698,
    longitude: 29.033191,
    rating: 4.8,
    reviewCount: 214,
  ),
  Business(
    id: 'biz-3',
    name: 'Caferağa Lokantası',
    category: BagCategory.restoran,
    address: 'Caferağa Mahallesi, Kadıköy',
    latitude: 40.992009,
    longitude: 29.021638,
    rating: 4.5,
    reviewCount: 86,
  ),
  Business(
    id: 'biz-4',
    name: 'Yeldeğirmeni Şarküteri',
    category: BagCategory.market,
    address: 'Karakolhane Caddesi, Yeldeğirmeni',
    latitude: 40.996514,
    longitude: 29.02969,
    rating: 4.6,
    reviewCount: 57,
  ),
  Business(
    id: 'biz-5',
    name: 'Kadife Sokak Kahvecisi',
    category: BagCategory.kafe,
    address: 'Kadife Sokak, Kadıköy',
    latitude: 40.990452,
    longitude: 29.03117,
    rating: 4.4,
    reviewCount: 92,
  ),
  Business(
    id: 'biz-6',
    name: 'Altıyol Börekçisi',
    category: BagCategory.firin,
    address: 'Altıyol, Kadıköy',
    latitude: 40.991995,
    longitude: 29.036267,
    rating: 4.3,
    reviewCount: 143,
  ),
  Business(
    id: 'biz-7',
    name: 'Rıhtım Ocakbaşı',
    category: BagCategory.restoran,
    address: 'Rıhtım Caddesi, Kadıköy',
    latitude: 40.998521,
    longitude: 29.020479,
    rating: 4.6,
    reviewCount: 301,
  ),
  Business(
    id: 'biz-8',
    name: 'Moda Manav & Market',
    category: BagCategory.market,
    address: 'Moda Caddesi, Kadıköy',
    latitude: 40.980572,
    longitude: 29.028034,
    rating: 4.2,
    reviewCount: 39,
  ),
  Business(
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

Business mockBusinessById(String id) =>
    mockBusinesses.firstWhere((business) => business.id == id);
