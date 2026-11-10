import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../discover/presentation/providers/discover_providers.dart';
import '../../data/mock_order_repository.dart';
import '../../domain/order.dart';
import '../../domain/order_exception.dart';
import 'order_providers.dart';

/// Ekranların çağırdığı sipariş işlemleri: ödeme + sipariş oluşturma ve
/// iptal. İşlemden sonra ilgili listeleri ve paket stoklarını yeniler.
final orderActionsProvider = Provider<OrderActions>(OrderActions.new);

class OrderActions {
  OrderActions(this._ref);

  final Ref _ref;

  /// Önce ödemeyi alır, sonra siparişi oluşturur. Sipariş oluşturulamazsa
  /// (ör. paket o arada tükendiyse) ödemeyi iade edip hatayı yeniden fırlatır.
  ///
  /// Gerçek iyzico/PayTR entegrasyonunda akış sunucuya taşınır: RPC paketi
  /// ayırır, ödeme sağlayıcısı onaylayınca (webhook) sipariş kesinleşir.
  Future<Order> checkout({required Bag bag, required int quantity}) async {
    final payment = await _ref
        .read(paymentServiceProvider)
        .pay(bag.price * quantity);
    try {
      final order = await _ref
          .read(orderRepositoryProvider)
          .createOrder(bag.id, quantity, paymentId: payment.paymentId);
      return order;
    } on OrderException {
      await _ref.read(paymentServiceProvider).refund(payment.paymentId);
      rethrow;
    } finally {
      _refresh(bag.id);
    }
  }

  /// Müşteri iptali; ücret iade edilir, paket tekrar satışa açılır.
  Future<Order> cancel(Order order) async {
    final cancelled = await _ref
        .read(orderRepositoryProvider)
        .cancelOrder(order.id);
    _ref.invalidate(orderByIdProvider(order.id));
    _refresh(order.bagId);
    return cancelled;
  }

  /// Teslim alınmış siparişe 1-5 puan verir.
  Future<Order> rate(Order order, int rating) async {
    final rated = await _ref
        .read(orderRepositoryProvider)
        .rateOrder(order.id, rating);
    _ref
      ..invalidate(pastOrdersProvider)
      ..invalidate(orderByIdProvider(order.id));
    return rated;
  }

  /// TODO(isletme-modu): Geçici, yalnızca debug. İşletme QR okuyup teslimi
  /// doğrulayana kadar teslim almayı taklit eder. Mock dışında bir şey yapmaz.
  Future<void> debugMarkPickedUp(Order order) async {
    final repository = _ref.read(orderRepositoryProvider);
    if (repository is! MockOrderRepository) return;
    await repository.debugMarkPickedUp(order.id);
    _ref.invalidate(orderByIdProvider(order.id));
    _refresh(order.bagId);
  }

  void _refresh(String bagId) {
    _ref
      ..invalidate(activeOrdersProvider)
      ..invalidate(pastOrdersProvider)
      ..invalidate(bagByIdProvider(bagId))
      ..invalidate(nearbyBagsProvider);
  }
}
