import '../domain/active_order.dart';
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

  @override
  Future<List<Bag>> getNearbyBags() async {
    await Future<void>.delayed(delay);
    return [
      Bag(
        id: 'bag-1',
        businessName: 'Moda Fırını',
        description: 'Sürpriz ekmek ve poğaça paketi',
        category: BagCategory.firin,
        pickupStart: _todayAt(19),
        pickupEnd: _todayAt(20),
        distanceKm: 0.4,
        originalPrice: 180,
        price: 60,
        remainingCount: 3,
        createdAt: _minutesAgo(95),
      ),
      Bag(
        id: 'bag-2',
        businessName: 'Bahariye Pastanesi',
        description: 'Günün pastaları ve kurabiyeler',
        category: BagCategory.pastane,
        pickupStart: _todayAt(20),
        pickupEnd: _todayAt(21),
        distanceKm: 0.6,
        originalPrice: 240,
        price: 80,
        remainingCount: 1,
        createdAt: _minutesAgo(60),
      ),
      Bag(
        id: 'bag-3',
        businessName: 'Caferağa Lokantası',
        description: 'Günün ev yemeklerinden karışık porsiyon',
        category: BagCategory.restoran,
        pickupStart: _todayAt(20, 30),
        pickupEnd: _todayAt(21, 30),
        distanceKm: 0.9,
        originalPrice: 270,
        price: 90,
        remainingCount: 4,
        createdAt: _minutesAgo(5),
      ),
      Bag(
        id: 'bag-4',
        businessName: 'Yeldeğirmeni Şarküteri',
        description: 'Peynir, şarküteri ve meze karışımı',
        category: BagCategory.market,
        pickupStart: _todayAt(21),
        pickupEnd: _todayAt(22),
        distanceKm: 1.3,
        originalPrice: 300,
        price: 100,
        remainingCount: 2,
        createdAt: _minutesAgo(40),
      ),
      Bag(
        id: 'bag-5',
        businessName: 'Kadife Sokak Kahvecisi',
        description: 'Sandviç ve tatlı paketi',
        category: BagCategory.kafe,
        pickupStart: _todayAt(18, 30),
        pickupEnd: _todayAt(19, 30),
        distanceKm: 0.7,
        originalPrice: 165,
        price: 55,
        remainingCount: 5,
        createdAt: _minutesAgo(120),
      ),
      Bag(
        id: 'bag-6',
        businessName: 'Altıyol Börekçisi',
        description: 'Su böreği ve kol böreği karışık',
        category: BagCategory.firin,
        pickupStart: _todayAt(17),
        pickupEnd: _todayAt(18),
        distanceKm: 1.1,
        originalPrice: 150,
        price: 50,
        remainingCount: 2,
        createdAt: _minutesAgo(15),
      ),
      Bag(
        id: 'bag-7',
        businessName: 'Rıhtım Ocakbaşı',
        description: 'Izgara ve pilav menüsü',
        category: BagCategory.restoran,
        pickupStart: _todayAt(22),
        pickupEnd: _todayAt(23),
        distanceKm: 1.6,
        originalPrice: 330,
        price: 110,
        remainingCount: 1,
        createdAt: _minutesAgo(25),
      ),
      Bag(
        id: 'bag-8',
        businessName: 'Moda Manav & Market',
        description: 'Mevsim meyve ve sebze kasası',
        category: BagCategory.market,
        pickupStart: _todayAt(20),
        pickupEnd: _todayAt(21, 30),
        distanceKm: 0.5,
        originalPrice: 210,
        price: 70,
        remainingCount: 6,
        createdAt: _minutesAgo(180),
      ),
    ];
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
