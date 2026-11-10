import 'dart:math';

import '../../bag/data/mock_bag_repository.dart';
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
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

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
    _orders[_orders.indexOf(order)] = cancelled;
    _bags.release(order.bagId, order.quantity);
    return cancelled;
  }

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
}
