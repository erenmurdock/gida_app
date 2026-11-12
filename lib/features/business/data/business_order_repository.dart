import '../../orders/domain/order.dart';
import '../domain/business_earnings.dart';

/// İşletmenin siparişleri (tüm müşterilerden) ve kazancı. Supabase'de
/// `business_orders` / `business_earnings` RPC'leri; yalnızca işletme üyeleri
/// okur. Müşterinin yalnızca kısa adı gelir (telefon/e-posta/kod gelmez).
/// Yalnızca `businessOrderRepositoryProvider` değiştirilir.
abstract interface class BusinessOrderRepository {
  /// Teslim başlangıcı [from] ile [to] arasında ([to] hariç) olan siparişler.
  Future<List<Order>> getOrders(
    String businessId, {
    required DateTime from,
    required DateTime to,
  });

  /// [month] ayının (ayın ilk günü) kazancı: teslim ve gelmedi kalemleri
  /// ayrı. Yalnızca sahip; çalışanda `EarningsForbiddenException` (GB003).
  Future<BusinessEarnings> getEarnings(String businessId, DateTime month);
}
