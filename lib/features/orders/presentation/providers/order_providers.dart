import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/supabase/supabase_providers.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../business/presentation/providers/business_providers.dart';
import '../../data/mock_order_repository.dart';
import '../../data/mock_payment_service.dart';
import '../../data/order_repository.dart';
import '../../data/payment_service.dart';
import '../../data/supabase_order_repository.dart';
import '../../domain/order.dart';

/// Siparişlerin kaynağı: `DATA_SOURCE=supabase` iken RPC'ler (`create_order`,
/// `cancel_order`, `my_orders`), yoksa mock. Oturum değişince yeniden kurulur.
final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  if (ref.watch(isSupabaseModeProvider)) {
    ref.watch(authUserProvider);
    return SupabaseOrderRepository(ref.watch(supabaseClientProvider));
  }
  final clock = ref.watch(clockProvider);
  final businesses = ref.watch(mockBusinessRepositoryProvider);
  return MockOrderRepository(
    bags: ref.watch(mockBagRepositoryProvider),
    clock: clock,
    commissionRateOf: (businessId) =>
        businesses
            .currentBusiness(businessId)
            ?.effectiveCommissionRate(clock()) ??
        0,
  );
});

/// Ödeme servisi. iyzico/PayTR entegrasyonunda yalnızca burası değişir.
final paymentServiceProvider = Provider<PaymentService>(
  (ref) => MockPaymentService(),
);

/// Teslim alınmayı bekleyen siparişler, en yakın teslim saati önce.
final activeOrdersProvider = FutureProvider<List<Order>>((ref) {
  ref.watch(currentDayProvider); // gün değişince yenilensin
  return ref.watch(orderRepositoryProvider).getActiveOrders();
});

/// Geçmiş siparişler, yeniden eskiye.
final pastOrdersProvider = FutureProvider<List<Order>>((ref) {
  ref.watch(currentDayProvider);
  return ref.watch(orderRepositoryProvider).getPastOrders();
});

/// Tek sipariş; bulunamazsa `null`.
final orderByIdProvider = FutureProvider.family<Order?, String>(
  (ref, id) => ref.watch(orderRepositoryProvider).getOrderById(id),
);

/// Keşfet'teki kart için en yakın teslim saatli aktif sipariş; yoksa `null`.
final nextActiveOrderProvider = Provider<AsyncValue<Order?>>(
  (ref) => ref
      .watch(activeOrdersProvider)
      .whenData((orders) => orders.isEmpty ? null : orders.first),
);
