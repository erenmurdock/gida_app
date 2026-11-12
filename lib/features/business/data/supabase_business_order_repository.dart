import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/turkey_time.dart';
import '../../orders/domain/order.dart';
import '../domain/business_earnings.dart';
import 'business_error_mapper.dart';
import 'business_order_repository.dart';
import 'business_order_row_mapper.dart';

/// İşletme siparişleri (`business_orders`) ve aylık kazanç
/// (`business_earnings`). Kazanç istemcide HESAPLANMAZ: sipariş listesi
/// komisyon döndürmez; sunucu özeti teslim ve gelmedi kalemleriyle verir.
class SupabaseBusinessOrderRepository implements BusinessOrderRepository {
  const SupabaseBusinessOrderRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Order>> getOrders(
    String businessId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      'business_orders',
      params: {
        'p_business_id': businessId,
        // Türkiye duvar saati → gerçek an (UTC).
        'p_baslangic': fromTurkeyTime(from).toIso8601String(),
        'p_bitis': fromTurkeyTime(to).toIso8601String(),
      },
    );
    return [
      for (final row in rows)
        businessOrderFromRow(
          Map<String, dynamic>.from(row as Map),
          businessId: businessId,
        ),
    ];
  }

  @override
  Future<BusinessEarnings> getEarnings(
    String businessId,
    DateTime month,
  ) async {
    try {
      final row = await _client.rpc<dynamic>(
        'business_earnings',
        params: {'p_business_id': businessId, 'p_ay': _dateText(month)},
      );
      return earningsFromRow(Map<String, dynamic>.from(row as Map));
    } on PostgrestException catch (e) {
      throw earningsErrorFrom(e);
    }
  }

  /// Ayın ilk günü, "YYYY-MM-01" (`date`; saat dilimi yok).
  static String _dateText(DateTime month) =>
      '${month.year.toString().padLeft(4, '0')}-'
      '${month.month.toString().padLeft(2, '0')}-01';
}
