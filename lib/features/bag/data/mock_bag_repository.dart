import '../../business/data/mock_businesses.dart';
import '../../business/domain/business.dart';
import '../../search/domain/bag_search.dart' as local_search;
import '../../search/domain/search_filters.dart';
import '../../../core/utils/geo.dart';
import '../../../core/utils/turkey_time.dart';
import '../domain/bag.dart';
import 'bag_repository.dart';

/// Backend hazır olana kadar kullanılan örnek veri kaynağı.
///
/// Kalan adetler bellekte tutulur; `MockOrderRepository` sipariş ve iptalde
/// [tryReserve] / [release] ile günceller. Supabase'de bu iş istemciden değil,
/// sipariş RPC'si içinde atomik `UPDATE bags SET kalan_adet = ...` ile yapılır.
///
/// İşletme tarafı (`MockBusinessBagRepository`) aynı nesneye [putBag] ile
/// yazar; böylece işletmenin açtığı paket Keşfet'te hemen görünür.
class MockBagRepository implements BagRepository {
  MockBagRepository({
    this.delay = const Duration(milliseconds: 300),
    DateTime Function()? clock,
    this._businessLookup,
  }) : _clock = clock ?? turkeyNow;

  final Duration delay;

  final DateTime Function() _clock;

  /// İşletme bilgisi kaynağı (`MockBusinessRepository.currentBusiness`);
  /// verilmezse sabit [mockBusinesses] kullanılır.
  final Business? Function(String businessId)? _businessLookup;

  /// Sipariş/iptal sonrası değişmiş kalan adetler (paket id → adet).
  final Map<String, int> _remaining = {};

  /// İşletmenin açtığı veya düzenlediği paketler (id → paket). Aynı id'li
  /// örnek paketin yerine geçer. Kalan adet yine [_remaining]'dedir.
  final Map<String, Bag> _published = {};
  int _nextId = 1;

  @override
  Future<List<Bag>> getTodayBagsOfBusinesses(Set<String> businessIds) async {
    final all = await getNearbyBags();
    return [
      for (final bag in all)
        if (businessIds.contains(bag.businessId)) bag,
    ];
  }

  Business _business(String id) =>
      _businessLookup?.call(id) ?? mockBusinessById(id);

  DateTime _todayAt(int hour, [int minute = 0]) {
    final now = _clock();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  DateTime _minutesAgo(int minutes) =>
      _clock().subtract(Duration(minutes: minutes));

  /// İşletme bilgileri (ad, kategori, adres, konum, puan) [mockBusinesses]
  /// listesinden gelir. Mesafe modelde tutulmaz, konumdan hesaplanır.
  /// Supabase'de bu birleştirme yakınlık RPC'sinde yapılır.
  Bag _bag({
    required String id,
    required String businessId,
    required String description,
    required DateTime pickupStart,
    required DateTime pickupEnd,
    required double originalPrice,
    required double price,
    required int remainingCount,
    required DateTime createdAt,
    List<String> tags = const [],
    int? totalCount,
  }) {
    final business = _business(businessId);
    return Bag(
      id: id,
      businessId: business.id,
      businessName: business.name,
      description: description,
      category: business.category,
      pickupStart: pickupStart,
      pickupEnd: pickupEnd,
      originalPrice: originalPrice,
      price: price,
      remainingCount: remainingCount,
      createdAt: createdAt,
      address: business.address,
      latitude: business.latitude,
      longitude: business.longitude,
      rating: business.rating,
      reviewCount: business.reviewCount,
      tags: tags,
      totalCount: totalCount,
    );
  }

  /// İşletmenin paketi için yeni id.
  String newBagId(String businessId) => 'bag-$businessId-${_nextId++}';

  /// İşletme bilgileri eklenmiş yeni paket (işletme tarafı paket açarken).
  Bag buildBag({
    required String id,
    required String businessId,
    required String description,
    required DateTime pickupStart,
    required DateTime pickupEnd,
    required double originalPrice,
    required double price,
    required int quantity,
    required List<String> tags,
  }) => _bag(
    id: id,
    businessId: businessId,
    description: description,
    pickupStart: pickupStart,
    pickupEnd: pickupEnd,
    originalPrice: originalPrice,
    price: price,
    remainingCount: quantity,
    totalCount: quantity,
    createdAt: _clock(),
    tags: tags,
  );

  /// Paketi ekler veya aynı id'li paketin yerine koyar (kalan adet dahil).
  /// Supabase'de `bags` tablosuna insert/update (RLS: yalnızca üyeler).
  void putBag(Bag bag) {
    _published[bag.id] = bag;
    _remaining[bag.id] = bag.remainingCount;
  }

  /// Örnek "dünkü" paketler: bugünkü örneklerle aynı, bir gün önce.
  List<Bag> yesterdayBags(String businessId) => [
    for (final bag in _bags())
      if (bag.businessId == businessId)
        bag.copyWith(
          pickupStart: bag.pickupStart.subtract(const Duration(days: 1)),
          pickupEnd: bag.pickupEnd.subtract(const Duration(days: 1)),
        ),
  ];

  List<Bag> _bags() => [
    _bag(
      id: 'bag-1',
      businessId: 'biz-1',
      description: 'Günün ekmek ve poğaçaları. Akşam elimizde ne kalırsa onu paketliyoruz.',
      pickupStart: _todayAt(19),
      pickupEnd: _todayAt(20),
      originalPrice: 180,
      price: 60,
      remainingCount: 3,
      // 2'si başka müşterilere satıldı (örnek işletme siparişleri).
      totalCount: 5,
      createdAt: _minutesAgo(95),
      tags: [BagTags.vejetaryen],
    ),
    _bag(
      id: 'bag-2',
      businessId: 'biz-2',
      description: 'Vitrinde kalan pasta dilimleri ve kurabiyeler. Her gün taze üretiyoruz, ertesi güne bırakmıyoruz.',
      pickupStart: _todayAt(20),
      pickupEnd: _todayAt(21),
      originalPrice: 240,
      price: 80,
      remainingCount: 1,
      createdAt: _minutesAgo(60),
      tags: [BagTags.vejetaryen],
    ),
    _bag(
      id: 'bag-3',
      businessId: 'biz-3',
      description: 'Günün tencere yemeklerinden kalanları karışık porsiyon olarak hazırlıyoruz. Genelde bir ana yemek, pilav ve bir yan yemek oluyor.',
      pickupStart: _todayAt(20, 30),
      pickupEnd: _todayAt(21, 30),
      originalPrice: 270,
      price: 90,
      remainingCount: 4,
      createdAt: _minutesAgo(5),
    ),
    _bag(
      id: 'bag-4',
      businessId: 'biz-4',
      description: 'Son kullanma tarihi yaklaşan peynir, şarküteri ve mezelerden bir seçki. Hepsini soğuk zincirde saklıyoruz.',
      pickupStart: _todayAt(21),
      pickupEnd: _todayAt(22),
      originalPrice: 300,
      price: 100,
      remainingCount: 2,
      createdAt: _minutesAgo(40),
      tags: [BagTags.glutensiz],
    ),
    _bag(
      id: 'bag-5',
      businessId: 'biz-5',
      description: 'Gün içinde satılmayan vegan sandviç, poğaça ve tatlılarımız. Hepsi bitkisel içerikle hazırlanıyor.',
      pickupStart: _todayAt(18, 30),
      pickupEnd: _todayAt(19, 30),
      originalPrice: 165,
      price: 55,
      remainingCount: 5,
      createdAt: _minutesAgo(120),
      tags: [BagTags.vegan, BagTags.vejetaryen],
    ),
    _bag(
      id: 'bag-6',
      businessId: 'biz-6',
      description: 'Gün boyu açtığımız böreklerden kalanlar. Su böreği, kol böreği ya da ıspanaklı çıkabilir.',
      pickupStart: _todayAt(17),
      pickupEnd: _todayAt(18),
      originalPrice: 150,
      price: 50,
      remainingCount: 2,
      createdAt: _minutesAgo(15),
      tags: [BagTags.vejetaryen],
    ),
    _bag(
      id: 'bag-7',
      businessId: 'biz-7',
      description: 'Akşam servisinden kalan ızgara ve pilav. Paketleri kapanıştan hemen önce hazırlıyoruz.',
      pickupStart: _todayAt(22),
      pickupEnd: _todayAt(23),
      originalPrice: 330,
      price: 110,
      remainingCount: 1,
      createdAt: _minutesAgo(25),
    ),
    _bag(
      id: 'bag-8',
      businessId: 'biz-8',
      description: 'Görüntüsü kusurlu ama tazeliğini koruyan mevsim meyve ve sebzeleri. Kasayı her gün yeniden dolduruyoruz.',
      pickupStart: _todayAt(20),
      pickupEnd: _todayAt(21, 30),
      originalPrice: 210,
      price: 70,
      remainingCount: 0,
      createdAt: _minutesAgo(180),
      tags: [BagTags.vegan, BagTags.vejetaryen, BagTags.glutensiz],
    ),
    // Aynı işletmenin ikinci paketi: favori ve günlük sınır işletme bazlıdır.
    _bag(
      id: 'bag-9',
      businessId: 'biz-1',
      description: 'Kapanışa yakın kalan tatlı çörek ve kurabiyeler. Ekmek paketinden ayrı hazırlanır.',
      pickupStart: _todayAt(20),
      pickupEnd: _todayAt(21),
      originalPrice: 135,
      price: 45,
      remainingCount: 2,
      createdAt: _minutesAgo(30),
      tags: [BagTags.vejetaryen],
    ),
  ];

  List<Bag> _currentBags() => [
    for (final bag in [
      for (final seed in _bags())
        if (!_published.containsKey(seed.id)) seed,
      ..._published.values,
    ])
      bag.withRemainingCount(_remaining[bag.id] ?? bag.remainingCount),
  ];

  /// İşletmenin bugünkü paketleri, beklemeden.
  List<Bag> todayBagsOf(String businessId) {
    final now = _clock();
    return [
      for (final bag in _currentBags())
        if (bag.businessId == businessId &&
            bag.pickupStart.year == now.year &&
            bag.pickupStart.month == now.month &&
            bag.pickupStart.day == now.day)
          bag,
    ];
  }

  /// Paketin şu anki hâli, beklemeden; bulunamazsa `null`.
  Bag? currentBag(String id) {
    for (final bag in _currentBags()) {
      if (bag.id == id) return bag;
    }
    return null;
  }

  /// `UPDATE bags SET kalan_adet = kalan_adet - n WHERE id = $1 AND
  /// kalan_adet >= n` karşılığı. Yeterli adet yoksa hiçbir şey değiştirmez
  /// ve `false` döner. Senkron olduğu için kontrol ile düşürme arasında
  /// başka bir işlem araya giremez.
  bool tryReserve(String bagId, int quantity) {
    final bag = currentBag(bagId);
    if (bag == null || bag.remainingCount < quantity) return false;
    _remaining[bagId] = bag.remainingCount - quantity;
    return true;
  }

  /// İptal edilen adetleri tekrar satışa açar.
  void release(String bagId, int quantity) {
    final bag = currentBag(bagId);
    if (bag == null) return;
    _remaining[bagId] = bag.remainingCount + quantity;
  }

  @override
  Future<List<Bag>> getNearbyBags({GeoPoint? location}) async {
    await Future<void>.delayed(delay);
    return _currentBags();
  }

  @override
  Future<List<Bag>> searchBags(
    SearchFilters filters, {
    required GeoPoint location,
    required DateTime now,
  }) async {
    final bags = await getNearbyBags();
    return local_search.searchBags(bags, filters, now: now, location: location);
  }

  @override
  Future<Bag?> getBagById(String id) async {
    await Future<void>.delayed(delay);
    return currentBag(id);
  }
}
