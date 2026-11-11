import '../../orders/domain/order.dart';

/// İşletmenin siparişleri (tüm müşterilerden). Supabase'de `orders`;
/// RLS ile yalnızca paketin işletmesinin üyeleri okur. Müşterinin yalnızca
/// adı gelir (telefon/e-posta gelmez). Yalnızca
/// `businessOrderRepositoryProvider` değiştirilir.
abstract interface class BusinessOrderRepository {
  /// Teslim başlangıcı [from] ile [to] arasında (ikisi dahil değil: [to]
  /// hariç) olan siparişler.
  Future<List<Order>> getOrders(
    String businessId, {
    required DateTime from,
    required DateTime to,
  });
}
