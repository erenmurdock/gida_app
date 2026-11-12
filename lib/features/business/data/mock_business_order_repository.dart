import '../../orders/data/mock_order_repository.dart';
import '../../orders/domain/order.dart';
import '../domain/business_earnings.dart';
import '../domain/business_stats.dart';
import 'business_order_repository.dart';

/// Müşteri tarafıyla AYNI [MockOrderRepository]'den okur.
class MockBusinessOrderRepository implements BusinessOrderRepository {
  MockBusinessOrderRepository({
    required this._orders,
    this.delay = const Duration(milliseconds: 300),
  });

  final MockOrderRepository _orders;
  final Duration delay;

  @override
  Future<List<Order>> getOrders(
    String businessId, {
    required DateTime from,
    required DateTime to,
  }) async {
    await Future<void>.delayed(delay);
    return [
      for (final order in _orders.ordersOfBusiness(businessId))
        if (!order.pickupStart.isBefore(from) && order.pickupStart.isBefore(to))
          order,
    ];
  }

  @override
  Future<BusinessEarnings> getEarnings(
    String businessId,
    DateTime month,
  ) async {
    await Future<void>.delayed(delay);
    return computeEarnings(_orders.ordersOfBusiness(businessId), month);
  }
}
