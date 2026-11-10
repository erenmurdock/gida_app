import 'dart:math';

import '../../bag/data/mock_bag_repository.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/order.dart';
import '../domain/order_exception.dart';
import '../domain/order_status.dart';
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
class MockOrderRepository implements OrderRepository {
  MockOrderRepository({
    required this._bags,
    this.delay = const Duration(milliseconds: 300),
    this.commissionRate = 0,
    bool seedHistory = true,
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure() {
    if (seedHistory) _orders.addAll(_seedHistory());
  }

  final MockBagRepository _bags;
  final Duration delay;

  /// İşletmenin güncel komisyon oranı. Mock işletmeler ücretsiz dönemde
  /// (`free_until`) sayılır; gerçekte RPC `businesses.commission_rate`'i
  /// siparişe kopyalar.
  final double commissionRate;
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

    final alreadyOrdered = _orders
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
      commissionRate: commissionRate,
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
    return _orders.where(_isPending).toList()
      ..sort((a, b) => a.pickupStart.compareTo(b.pickupStart));
  }

  @override
  Future<List<Order>> getPastOrders() async {
    await Future<void>.delayed(delay);
    return _orders.where((order) => !_isPending(order)).toList()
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
    _replace(order, cancelled);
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
    _replace(order, rated);
    return rated;
  }

  /// TODO(isletme-modu): Geçici. İşletme QR okuyup teslimi doğrulayana kadar
  /// teslim almayı taklit eder; yalnızca debug modunda çağrılır.
  Future<Order> debugMarkPickedUp(String orderId) async {
    await Future<void>.delayed(delay);
    final order = _find(orderId);
    if (order == null) throw const OrderNotFoundException();
    if (!order.isActive) throw const OrderNotActiveException();
    final pickedUp = order.copyWith(status: OrderStatus.teslimEdildi);
    _replace(order, pickedUp);
    return pickedUp;
  }

  void _replace(Order old, Order updated) =>
      _orders[_orders.indexOf(old)] = updated;

  Order? _find(String id) {
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  /// Ödenmiş ve teslim penceresi henüz kapanmamış. (Gerçek sistemde süresi
  /// geçen siparişleri zamanlanmış bir iş `gelmedi` yapar.)
  bool _isPending(Order order) =>
      order.isActive && _clock().isBefore(order.pickupEnd);

  /// 000000–999999 arası, başta sıfır olabilir. Gerçekte RPC üretir.
  String _newPickupCode() =>
      _random.nextInt(1000000).toString().padLeft(6, '0');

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
        commissionRate: commissionRate,
        status: status,
        pickupCode: '${n}0${n}2${n}3',
        createdAt: start.subtract(const Duration(hours: 3)),
        paymentId: 'mock-pay-past-$n',
        rating: rating,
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
}
