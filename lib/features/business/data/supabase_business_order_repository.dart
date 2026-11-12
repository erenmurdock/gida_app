import '../../../core/supabase/supabase_not_connected_exception.dart';
import '../../orders/domain/order.dart';
import 'business_order_repository.dart';

/// İşletmenin siparişleri Supabase'de henüz bağlanmadı (TODO(asama7)):
/// çökmek yerine açık bir hata verir.
class SupabaseBusinessOrderRepository implements BusinessOrderRepository {
  const SupabaseBusinessOrderRepository();

  @override
  Future<List<Order>> getOrders(
    String businessId, {
    required DateTime from,
    required DateTime to,
  }) async => throw const SupabaseNotConnectedException(
    'İşletme siparişleri henüz Supabase\'e bağlanmadı (Aşama 7).',
  );
}
