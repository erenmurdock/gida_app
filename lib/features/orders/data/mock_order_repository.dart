import 'dart:math';

import '../../bag/data/mock_bag_repository.dart';
import '../../../core/utils/turkey_time.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/order.dart';
import '../domain/order_exception.dart';
import '../domain/order_status.dart';
import '../domain/pickup_exception.dart';
import '../domain/pickup_qr.dart';
import 'order_repository.dart';

/// Backend hazır olana kadar siparişleri bellekte tutan veri kaynağı.
///
/// GERÇEK SİSTEMDE: [createOrder] ve [cancelOrder] içindeki tüm kontroller
/// (tükendi, rezervasyon süresi, kişi başı günlük sınır, iptal süresi) ve
/// `kalan_adet` güncellemesi tek bir Supabase RPC'si (PostgreSQL fonksiyonu)
/// içinde, tek transaction'da atomik yapılır:
/// `UPDATE bags SET kalan_adet = kalan_adet - n WHERE id = $1 AND
/// kalan_adet >= n` ve etkilenen satır sayısı kontrol edilir. İstemci hiçbir
/// zaman kalan adedi kendisi hesaplamaz.
///
/// Mock'ta bekleme ([delay]) en başta yapılır; sonrasındaki kontrol ve
/// güncellemeler senkron olduğu için araya başka bir sipariş giremez.
///
/// Tüm müşterilerin siparişleri burada durur; [OrderRepository] metodları
/// yalnızca oturumdaki kullanıcının ([userId]) siparişlerini görür (RLS
/// karşılığı). İşletme paneli [ordersOfBusiness] ile okur.
///
/// "Gelmedi": teslim bitişi geçmiş ve hâlâ `odendi` olan siparişler her
/// okumada `gelmedi` olarak döner ([_resolve]). GERÇEK SİSTEMDE bunu
/// zamanlanmış bir iş (pg_cron / Edge Function) yapar:
/// `UPDATE orders SET durum = 'gelmedi' WHERE durum = 'odendi' AND
/// teslim_bitis < now()`.
class MockOrderRepository implements OrderRepository {
  MockOrderRepository({
    required this._bags,
    this.delay = const Duration(milliseconds: 300),
    this.commissionRate = 0,
    this.commissionRateOf,
    this.userId = 'user-1',
    this.customerName = 'Deniz Kaya',
    bool seedHistory = true,
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? turkeyNow,
       _random = random ?? Random.secure() {
    if (seedHistory) {
      _orders
        ..addAll(_seedHistory())
        ..addAll(_seedBusinessOrders());
    }
  }

  final MockBagRepository _bags;
  final Duration delay;

  /// Komisyon oranı ([commissionRateOf] verilmezse). Gerçekte RPC
  /// işletmenin o anki oranını (ücretsiz dönemde 0) siparişe kopyalar.
  final double commissionRate;

  /// İşletmenin o anki komisyon oranı (`Business.effectiveCommissionRate`).
  final double Function(String businessId)? commissionRateOf;

  /// Oturumdaki müşteri (mock kullanıcı) ve adı.
  final String userId;
  final String customerName;
  final DateTime Function() _clock;
  final Random _random;

  final List<Order> _orders = [];
  int _nextId = 1;

  @override
  Future<Order> createOrder(
    String bagId,
    int quantity, {
    String? paymentId,
  }) async {
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'en az 1 olmalı');
    }
    await Future<void>.delayed(delay);

    final now = _clock();
    final bag = _bags.currentBag(bagId);
    if (bag == null) throw const BagNotFoundException();
    if (bag.isSoldOut) throw const SoldOutException(remaining: 0);
    if (!bag.isReservationOpen(now)) throw const ReservationClosedException();

    final alreadyOrdered = _mine
        .where(
          (order) =>
              order.businessId == bag.businessId &&
              !order.status.isCancelled &&
              _isSameDay(order.pickupStart, bag.pickupStart),
        )
        .fold(0, (sum, order) => sum + order.quantity);
    if (alreadyOrdered + quantity > Order.maxPerBusinessPerDay) {
      throw LimitExceededException(alreadyOrdered: alreadyOrdered);
    }

    if (!_bags.tryReserve(bagId, quantity)) {
      throw SoldOutException(remaining: bag.remainingCount);
    }

    final order = Order(
      id: 'order-${_nextId++}',
      bagId: bag.id,
      customerId: userId,
      customerName: customerName,
      businessId: bag.businessId,
      businessName: bag.businessName,
      category: bag.category,
      address: bag.address,
      latitude: bag.latitude,
      longitude: bag.longitude,
      pickupStart: bag.pickupStart,
      pickupEnd: bag.pickupEnd,
      quantity: quantity,
      unitPrice: bag.price,
      totalPrice: bag.price * quantity,
      originalTotal: bag.originalPrice * quantity,
      commissionRate: _rateOf(bag.businessId),
      status: OrderStatus.odendi,
      pickupCode: _newPickupCode(),
      createdAt: now,
      paymentId: paymentId,
    );
    _orders.add(order);
    return order;
  }

  @override
  Future<Order?> getOrderById(String id) async {
    await Future<void>.delayed(delay);
    return _find(id);
  }

  @override
  Future<List<Order>> getActiveOrders() async {
    await Future<void>.delayed(delay);
    return _mine.where(_isPending).toList()
      ..sort((a, b) => a.pickupStart.compareTo(b.pickupStart));
  }

  @override
  Future<List<Order>> getPastOrders() async {
    await Future<void>.delayed(delay);
    return _mine.where((order) => !_isPending(order)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Order> cancelOrder(String orderId) async {
    await Future<void>.delayed(delay);

    final order = _find(orderId);
    if (order == null) throw const OrderNotFoundException();
    if (!order.isActive) throw const OrderNotActiveException();
    if (!order.canCancelForFree(_clock())) {
      throw const CancellationClosedException();
    }

    final cancelled = order.copyWith(status: OrderStatus.iptalMusteri);
    _replace(cancelled);
    _bags.release(order.bagId, order.quantity);
    return cancelled;
  }

  @override
  Future<Order> rateOrder(String orderId, int rating) async {
    if (rating < Order.minRating || rating > Order.maxRating) {
      throw RangeError.range(rating, Order.minRating, Order.maxRating);
    }
    await Future<void>.delayed(delay);

    final order = _find(orderId);
    if (order == null) throw const OrderNotFoundException();
    if (order.status != OrderStatus.teslimEdildi) {
      throw const OrderNotRateableException();
    }
    if (order.rating != null) throw const AlreadyRatedException();

    final rated = order.copyWith(rating: rating);
    _replace(rated);
    return rated;
  }

  /// Bkz. [OrderRepository.verifyPickup]. Mock tüm müşterilerin
  /// siparişlerinde arar; üyelik kontrolü yok (Supabase'de RPC yapar).
  /// Bekleme en başta; sonrası senkron, aynı sipariş iki kez teslim edilemez.
  @override
  Future<Order> verifyPickup(
    String businessId,
    PickupInput input, {
    bool allowEarly = false,
  }) async {
    await Future<void>.delayed(delay);

    final order = _findForPickup(businessId, input);
    if (order.businessId != businessId) {
      throw const PickupWrongBusinessException();
    }
    final now = _clock();
    if (!_isSameDay(order.pickupStart, now)) {
      throw const PickupNotTodayException();
    }
    switch (order.status) {
      case OrderStatus.iptalMusteri || OrderStatus.iptalIsletme:
        throw const PickupCancelledException();
      case OrderStatus.teslimEdildi:
        throw AlreadyPickedUpException(pickedUpAt: order.pickedUpAt);
      case OrderStatus.gelmedi:
        throw PickupExpiredException(pickupEnd: order.pickupEnd);
      case OrderStatus.odendi:
        break;
    }
    if (!allowEarly && now.isBefore(order.pickupStart)) {
      throw PickupTooEarlyException(order: order);
    }

    final delivered = order.copyWith(
      status: OrderStatus.teslimEdildi,
      pickedUpAt: now,
    );
    _replace(delivered);
    return delivered;
  }

  /// Sunucudaki deneme sınırı (CLAUDE.md "Kaba kuvvet"): sipariş başına 5,
  /// siparişe bağlanamayan (bulunamayan/başka işletmeye ait id, elle kod)
  /// yanlışlar işletme başına 10; pencere 15 dk. Kilitliyken doğru kod da
  /// reddedilir.
  static const _orderAttemptLimit = 5;
  static const _businessAttemptLimit = 10;
  static const _attemptWindow = Duration(minutes: 15);

  /// Yanlış denemeler; `orderId == null` siparişe bağlanamayanlardır.
  final List<({String businessId, String? orderId, DateTime at})> _wrong = [];

  /// QR: id + kod eşleşmeli. Elle kod: önce bu işletmenin bugünkü
  /// siparişleri (bekleyenler önce), yoksa herhangi bir sipariş (başka
  /// işletmeye ait olduğunu söyleyebilmek için).
  ///
  /// Bulunamazsa [PickupCodeNotFoundException] (kalan hakla) fırlatır;
  /// kilitliyse [PickupLockedException]. Biçimi bozuk girdi deneme sayılmaz.
  Order _findForPickup(String businessId, PickupInput input) {
    final all = _orders.map(_resolve).toList();
    switch (input) {
      case QrPickupInput(:final payload):
        final parsed = PickupQr.parse(payload);
        if (parsed == null) throw const PickupCodeNotFoundException();
        final byId = all.where((o) => o.id == parsed.orderId).firstOrNull;
        if (byId != null && byId.businessId == businessId) {
          _checkLock(businessId, byId.id);
          if (byId.pickupCode == parsed.pickupCode) return byId;
          throw _recordWrong(businessId, byId.id);
        }
        _checkLock(businessId, null);
        if (byId != null && byId.pickupCode == parsed.pickupCode) return byId;
        throw _recordWrong(businessId, null);
      case CodePickupInput(:final code):
        if (!PickupQr.isPickupCode(code)) {
          throw const PickupCodeNotFoundException();
        }
        _checkLock(businessId, null);
        final matches = all.where((order) => order.pickupCode == code).toList()
          ..sort(
            (a, b) => _pickupRank(
              a,
              businessId,
            ).compareTo(_pickupRank(b, businessId)),
          );
        if (matches.isEmpty) throw _recordWrong(businessId, null);
        return matches.first;
    }
  }

  Iterable<DateTime> _recentWrong(String businessId, String? orderId) {
    final since = _clock().subtract(_attemptWindow);
    return [
      for (final w in _wrong)
        if (w.businessId == businessId &&
            w.orderId == orderId &&
            w.at.isAfter(since))
          w.at,
    ];
  }

  void _checkLock(String businessId, String? orderId) {
    final limit = orderId == null ? _businessAttemptLimit : _orderAttemptLimit;
    final recent = _recentWrong(businessId, orderId).toList();
    if (recent.length < limit) return;
    final last = recent.reduce((a, b) => a.isAfter(b) ? a : b);
    throw PickupLockedException(until: last.add(_attemptWindow));
  }

  /// Yanlış denemeyi yazar; kalan hakla hata döndürür (hak bittiyse kilit).
  PickupException _recordWrong(String businessId, String? orderId) {
    final limit = orderId == null ? _businessAttemptLimit : _orderAttemptLimit;
    final before = _recentWrong(businessId, orderId).length;
    final now = _clock();
    _wrong.add((businessId: businessId, orderId: orderId, at: now));
    final left = limit - before - 1;
    return left <= 0
        ? PickupLockedException(until: now.add(_attemptWindow))
        : PickupCodeNotFoundException(remainingAttempts: left);
  }

  int _pickupRank(Order order, String businessId) {
    final today = _isSameDay(order.pickupStart, _clock());
    if (order.businessId == businessId && today && order.isActive) return 0;
    if (order.businessId == businessId && today) return 1;
    if (order.businessId == businessId) return 2;
    return 3;
  }

  void _replace(Order updated) =>
      _orders[_orders.indexWhere((order) => order.id == updated.id)] = updated;

  double _rateOf(String businessId) =>
      commissionRateOf?.call(businessId) ?? commissionRate;

  /// Oturumdaki kullanıcının siparişleri ("gelmedi" hesaplanmış).
  Iterable<Order> get _mine =>
      _orders.where((order) => order.customerId == userId).map(_resolve);

  /// Teslim bitişi geçmiş ve hâlâ ödenmiş görünen sipariş "gelmedi"dir.
  Order _resolve(Order order) =>
      order.status == OrderStatus.odendi && !_clock().isBefore(order.pickupEnd)
      ? order.copyWith(status: OrderStatus.gelmedi)
      : order;

  /// İşletmenin tüm müşterilerden gelen siparişleri, beklemeden (işletme
  /// paneli; Supabase'de RLS ile yalnızca işletme üyeleri okur).
  List<Order> ordersOfBusiness(String businessId) => [
    for (final order in _orders)
      if (order.businessId == businessId) _resolve(order),
  ];

  /// Kullanıcının kendi siparişi (başkasınınki bulunmaz).
  Order? _find(String id) {
    for (final order in _mine) {
      if (order.id == id) return order;
    }
    return null;
  }

  /// Ödenmiş ve teslim penceresi henüz kapanmamış ([_mine] "gelmedi"yi
  /// zaten hesaplamıştır).
  bool _isPending(Order order) => order.isActive;

  /// 000000–999999 arası, başta sıfır olabilir; bekleyen siparişler
  /// arasında benzersiz (elle girilen kod tek siparişe denk gelsin).
  /// Gerçekte RPC üretir.
  String _newPickupCode() {
    while (true) {
      final code = _random.nextInt(1000000).toString().padLeft(6, '0');
      final taken = _orders.any(
        (order) => order.pickupCode == code && _resolve(order).isActive,
      );
      if (!taken) return code;
    }
  }

  /// Örnek teslim zamanı: teslim başlangıcından 10 dk sonra; bu henüz
  /// gelmediyse (bugünkü örnek, saat erken) şimdiden 10 dk önce.
  static DateTime _seedPickupTime(DateTime start, DateTime now) {
    final time = start.add(const Duration(minutes: 10));
    return time.isAfter(now) ? now.subtract(const Duration(minutes: 10)) : time;
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Son 2 haftaya yayılmış örnek geçmiş: 3 teslim alındı (biri puansız),
  /// 1 iptal, 1 gelmedi.
  List<Order> _seedHistory() {
    final now = _clock();
    Order past({
      required int n,
      required int daysAgo,
      required String businessId,
      required String businessName,
      required BagCategory category,
      required String address,
      required int quantity,
      required double unitPrice,
      required OrderStatus status,
      int? rating,
    }) {
      final day = DateTime(now.year, now.month, now.day - daysAgo);
      final start = day.add(const Duration(hours: 19));
      return Order(
        id: 'order-past-$n',
        bagId: 'bag-past-$n',
        customerId: userId,
        customerName: customerName,
        businessId: businessId,
        businessName: businessName,
        category: category,
        address: address,
        latitude: 40.9870,
        longitude: 29.0260,
        pickupStart: start,
        pickupEnd: start.add(const Duration(hours: 1)),
        quantity: quantity,
        unitPrice: unitPrice,
        totalPrice: unitPrice * quantity,
        originalTotal: unitPrice * 3 * quantity,
        commissionRate: _rateOf(businessId),
        status: status,
        pickupCode: '${n}0${n}2${n}3',
        createdAt: start.subtract(const Duration(hours: 3)),
        paymentId: 'mock-pay-past-$n',
        rating: rating,
        pickedUpAt: status == OrderStatus.teslimEdildi
            ? start.add(const Duration(minutes: 10))
            : null,
      );
    }

    return [
      past(
        n: 1,
        daysAgo: 1,
        businessId: 'biz-2',
        businessName: 'Bahariye Pastanesi',
        category: BagCategory.pastane,
        address: 'Bahariye Caddesi, Kadıköy',
        quantity: 1,
        unitPrice: 80,
        status: OrderStatus.teslimEdildi,
      ),
      past(
        n: 2,
        daysAgo: 4,
        businessId: 'biz-3',
        businessName: 'Caferağa Lokantası',
        category: BagCategory.restoran,
        address: 'Caferağa Mahallesi, Kadıköy',
        quantity: 1,
        unitPrice: 90,
        status: OrderStatus.teslimEdildi,
        rating: 5,
      ),
      past(
        n: 3,
        daysAgo: 7,
        businessId: 'biz-1',
        businessName: 'Moda Fırını',
        category: BagCategory.firin,
        address: 'Moda Caddesi, Kadıköy',
        quantity: 2,
        unitPrice: 60,
        status: OrderStatus.teslimEdildi,
        rating: 4,
      ),
      past(
        n: 4,
        daysAgo: 9,
        businessId: 'biz-8',
        businessName: 'Moda Manav & Market',
        category: BagCategory.market,
        address: 'Moda Caddesi, Kadıköy',
        quantity: 1,
        unitPrice: 70,
        status: OrderStatus.iptalMusteri,
      ),
      past(
        n: 5,
        daysAgo: 13,
        businessId: 'biz-9',
        businessName: 'Kadıköy Simitçisi',
        category: BagCategory.firin,
        address: 'Söğütlüçeşme Caddesi, Kadıköy',
        quantity: 1,
        unitPrice: 40,
        status: OrderStatus.gelmedi,
      ),
    ];
  }

  /// Başka müşterilerin "Moda Fırını" siparişleri (işletme paneli için):
  /// bugün `bag-1`'den 2 adet (biri bekliyor, biri teslim edildi; `bag-1`'in
  /// satılan 2 adedi bunlardır) ve bu ayın önceki günlerinden teslim edilenler.
  List<Order> _seedBusinessOrders() {
    final now = _clock();
    final bag = _bags.currentBag('bag-1');
    if (bag == null) return const [];

    Order other({
      required int n,
      required String name,
      required int daysAgo,
      required int quantity,
      required OrderStatus status,
      required String code,
    }) {
      final shift = Duration(days: daysAgo);
      return Order(
        id: 'order-biz1-$n',
        bagId: daysAgo == 0 ? bag.id : 'bag-biz1-past-$n',
        customerId: 'customer-$n',
        customerName: name,
        businessId: bag.businessId,
        businessName: bag.businessName,
        category: bag.category,
        address: bag.address,
        latitude: bag.latitude,
        longitude: bag.longitude,
        pickupStart: bag.pickupStart.subtract(shift),
        pickupEnd: bag.pickupEnd.subtract(shift),
        quantity: quantity,
        unitPrice: bag.price,
        totalPrice: bag.price * quantity,
        originalTotal: bag.originalPrice * quantity,
        commissionRate: _rateOf(bag.businessId),
        status: status,
        pickupCode: code,
        createdAt: now.subtract(shift).subtract(const Duration(hours: 2)),
        paymentId: 'mock-pay-biz1-$n',
        pickedUpAt: status == OrderStatus.teslimEdildi
            ? _seedPickupTime(bag.pickupStart.subtract(shift), now)
            : null,
      );
    }

    return [
      other(
        n: 1,
        name: 'Mert Aksoy',
        daysAgo: 0,
        quantity: 1,
        status: OrderStatus.odendi,
        code: '418207',
      ),
      other(
        n: 2,
        name: 'Selin Yıldız',
        daysAgo: 0,
        quantity: 1,
        status: OrderStatus.teslimEdildi,
        code: '552318',
      ),
      // Ay başına denk gelirse geçen aya düşer; kazanç yalnızca bu ayı sayar.
      other(
        n: 3,
        name: 'Ayşe Tan',
        daysAgo: 2,
        quantity: 2,
        status: OrderStatus.teslimEdildi,
        code: '730114',
      ),
      other(
        n: 4,
        name: 'Can Öz',
        daysAgo: 5,
        quantity: 1,
        status: OrderStatus.teslimEdildi,
        code: '264950',
      ),
    ];
  }
}
