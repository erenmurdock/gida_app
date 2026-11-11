import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../orders/domain/order.dart';
import '../../../orders/domain/pickup_qr.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import 'business_panel_providers.dart';

/// Teslim doğrulama (QR okutma ekranı). Başarılı teslimden sonra işletme
/// paneli ("Teslim bekleyenler", kazanç) ve müşteri tarafı (Aktif → Geçmiş,
/// puanlama) yenilenir.
final pickupActionsProvider = Provider<PickupActions>(PickupActions.new);

class PickupActions {
  PickupActions(this._ref);

  final Ref _ref;

  /// Hata/uyarı durumunda `PickupException` fırlatır (bkz.
  /// `OrderRepository.verifyPickup`).
  Future<Order> verify(PickupInput input, {bool allowEarly = false}) async {
    final businessId = _ref.read(activeBusinessIdProvider);
    if (businessId == null) throw StateError('İşletme modunda değil.');
    final order = await _ref
        .read(orderRepositoryProvider)
        .verifyPickup(businessId, input, allowEarly: allowEarly);
    _ref
      ..invalidate(todayBusinessOrdersProvider)
      ..invalidate(monthlyEarningsProvider)
      ..invalidate(todayBagProvider)
      ..invalidate(activeOrdersProvider)
      ..invalidate(pastOrdersProvider)
      ..invalidate(orderByIdProvider(order.id))
      ..invalidate(bagByIdProvider(order.bagId));
    return order;
  }
}
