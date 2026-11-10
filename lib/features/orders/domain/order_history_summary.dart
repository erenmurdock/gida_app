import 'order.dart';
import 'order_status.dart';

/// "Bugüne kadar X paket kurtardın · Toplam Y ₺ tasarruf ettin" özeti.
/// Yalnızca teslim alınan siparişler sayılır.
class OrderHistorySummary {
  const OrderHistorySummary({required this.bagCount, required this.savings});

  factory OrderHistorySummary.fromOrders(Iterable<Order> orders) {
    var bagCount = 0;
    var savings = 0.0;
    for (final order in orders) {
      if (order.status != OrderStatus.teslimEdildi) continue;
      bagCount += order.quantity;
      savings += order.savings;
    }
    return OrderHistorySummary(bagCount: bagCount, savings: savings);
  }

  /// Kurtarılan paket adedi.
  final int bagCount;

  /// İndirimsiz toplam − ödenen toplam.
  final double savings;
}
