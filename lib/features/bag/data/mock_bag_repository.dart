import '../../orders/domain/active_order.dart';
import '../domain/bag.dart';
import '../domain/bag_category.dart';
import 'bag_repository.dart';

/// Backend hazır olana kadar kullanılan örnek veri kaynağı.
class MockBagRepository implements BagRepository {
  MockBagRepository({
    this.delay = const Duration(milliseconds: 300),
    this.hasActiveOrder = true,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration delay;
  final bool hasActiveOrder;
  final DateTime Function() _clock;

  DateTime _todayAt(int hour, [int minute = 0]) {
    final now = _clock();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  DateTime _minutesAgo(int minutes) =>
      _clock().subtract(Duration(minutes: minutes));

  List<Bag> _bags() => [
    Bag(
      id: 'bag-1',
      businessName: 'Moda Fırını',
      description: 'Günün ekmek ve poğaçaları. Akşam elimizde ne kalırsa onu paketliyoruz.',
      category: BagCategory.firin,
      pickupStart: _todayAt(19),
      pickupEnd: _todayAt(20),
      distanceKm: 0.4,
      originalPrice: 180,
      price: 60,
      remainingCount: 3,
      createdAt: _minutesAgo(95),
      address: 'Moda Caddesi, Kadıköy',
      latitude: 40.9866,
      longitude: 29.0254,
      rating: 4.7,
      reviewCount: 128,
    ),
    Bag(
      id: 'bag-2',
      businessName: 'Bahariye Pastanesi',
      description: 'Vitrinde kalan pasta dilimleri ve kurabiyeler. Her gün taze üretiyoruz, ertesi güne bırakmıyoruz.',
      category: BagCategory.pastane,
      pickupStart: _todayAt(20),
      pickupEnd: _todayAt(21),
      distanceKm: 0.6,
      originalPrice: 240,
      price: 80,
      remainingCount: 1,
      createdAt: _minutesAgo(60),
      address: 'Bahariye Caddesi, Kadıköy',
      latitude: 40.9890,
      longitude: 29.0290,
      rating: 4.8,
      reviewCount: 214,
    ),
    Bag(
      id: 'bag-3',
      businessName: 'Caferağa Lokantası',
      description: 'Günün tencere yemeklerinden kalanları karışık porsiyon olarak hazırlıyoruz. Genelde bir ana yemek, pilav ve bir yan yemek oluyor.',
      category: BagCategory.restoran,
      pickupStart: _todayAt(20, 30),
      pickupEnd: _todayAt(21, 30),
      distanceKm: 0.9,
      originalPrice: 270,
      price: 90,
      remainingCount: 4,
      createdAt: _minutesAgo(5),
      address: 'Caferağa Mahallesi, Kadıköy',
      latitude: 40.9855,
      longitude: 29.0275,
      rating: 4.5,
      reviewCount: 86,
    ),
    Bag(
      id: 'bag-4',
      businessName: 'Yeldeğirmeni Şarküteri',
      description: 'Son kullanma tarihi yaklaşan peynir, şarküteri ve mezelerden bir seçki. Hepsini soğuk zincirde saklıyoruz.',
      category: BagCategory.market,
      pickupStart: _todayAt(21),
      pickupEnd: _todayAt(22),
      distanceKm: 1.3,
      originalPrice: 300,
      price: 100,
      remainingCount: 2,
      createdAt: _minutesAgo(40),
      address: 'Karakolhane Caddesi, Yeldeğirmeni',
      latitude: 40.9945,
      longitude: 29.0270,
      rating: 4.6,
      reviewCount: 57,
    ),
    Bag(
      id: 'bag-5',
      businessName: 'Kadife Sokak Kahvecisi',
      description: 'Gün içinde satılmayan sandviç ve tatlılarımız. Sabah hazırladıklarımızı akşam size ayırıyoruz.',
      category: BagCategory.kafe,
      pickupStart: _todayAt(18, 30),
      pickupEnd: _todayAt(19, 30),
      distanceKm: 0.7,
      originalPrice: 165,
      price: 55,
      remainingCount: 5,
      createdAt: _minutesAgo(120),
      address: 'Kadife Sokak, Kadıköy',
      latitude: 40.9878,
      longitude: 29.0280,
      rating: 4.4,
      reviewCount: 92,
    ),
    Bag(
      id: 'bag-6',
      businessName: 'Altıyol Börekçisi',
      description: 'Gün boyu açtığımız böreklerden kalanlar. Su böreği, kol böreği ya da ıspanaklı çıkabilir.',
      category: BagCategory.firin,
      pickupStart: _todayAt(17),
      pickupEnd: _todayAt(18),
      distanceKm: 1.1,
      originalPrice: 150,
      price: 50,
      remainingCount: 2,
      createdAt: _minutesAgo(15),
      address: 'Altıyol, Kadıköy',
      latitude: 40.9907,
      longitude: 29.0293,
      rating: 4.3,
      reviewCount: 143,
    ),
    Bag(
      id: 'bag-7',
      businessName: 'Rıhtım Ocakbaşı',
      description: 'Akşam servisinden kalan ızgara ve pilav. Paketleri kapanıştan hemen önce hazırlıyoruz.',
      category: BagCategory.restoran,
      pickupStart: _todayAt(22),
      pickupEnd: _todayAt(23),
      distanceKm: 1.6,
      originalPrice: 330,
      price: 110,
      remainingCount: 1,
      createdAt: _minutesAgo(25),
      address: 'Rıhtım Caddesi, Kadıköy',
      latitude: 40.9915,
      longitude: 29.0230,
      rating: 4.6,
      reviewCount: 301,
    ),
    Bag(
      id: 'bag-8',
      businessName: 'Moda Manav & Market',
      description: 'Görüntüsü kusurlu ama tazeliğini koruyan mevsim meyve ve sebzeleri. Kasayı her gün yeniden dolduruyoruz.',
      category: BagCategory.market,
      pickupStart: _todayAt(20),
      pickupEnd: _todayAt(21, 30),
      distanceKm: 0.5,
      originalPrice: 210,
      price: 70,
      remainingCount: 0,
      createdAt: _minutesAgo(180),
      address: 'Moda Caddesi, Kadıköy',
      latitude: 40.9840,
      longitude: 29.0262,
      rating: 4.2,
      reviewCount: 39,
    ),
  ];

  @override
  Future<List<Bag>> getNearbyBags() async {
    await Future<void>.delayed(delay);
    return _bags();
  }

  @override
  Future<Bag?> getBagById(String id) async {
    await Future<void>.delayed(delay);
    for (final bag in _bags()) {
      if (bag.id == id) return bag;
    }
    return null;
  }

  @override
  Future<ActiveOrder?> getActiveOrder() async {
    await Future<void>.delayed(delay);
    if (!hasActiveOrder) return null;
    return ActiveOrder(
      businessName: 'Moda Fırını',
      pickupStart: _todayAt(19),
      pickupEnd: _todayAt(20),
    );
  }
}
