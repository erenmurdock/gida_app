import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/supabase/supabase_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../../core/utils/clock.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../favorites/presentation/providers/favorites_providers.dart';
import '../../../orders/data/mock_order_repository.dart';
import '../../../orders/domain/order.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../data/business_bag_repository.dart';
import '../../data/business_order_repository.dart';
import '../../data/mock_business_bag_repository.dart';
import '../../data/mock_business_order_repository.dart';
import '../../data/supabase_business_bag_repository.dart';
import '../../data/supabase_business_order_repository.dart';
import '../../domain/bag_draft.dart';
import '../../domain/business.dart';
import '../../domain/business_earnings.dart';
import '../../domain/business_member.dart';
import 'app_mode_providers.dart';
import 'business_providers.dart';

/// İşletmenin paketleri: Supabase modunda `bags` tablosu + RPC; mock modda
/// müşteri tarafıyla aynı mock veriye yazar.
final businessBagRepositoryProvider = Provider<BusinessBagRepository>(
  (ref) => ref.watch(isSupabaseModeProvider)
      ? SupabaseBusinessBagRepository(
          ref.watch(supabaseClientProvider),
          clock: ref.watch(clockProvider),
        )
      : MockBusinessBagRepository(
          bags: ref.watch(mockBagRepositoryProvider),
          clock: ref.watch(clockProvider),
        ),
);

/// İşletmenin siparişleri ve kazancı: Supabase modunda RPC'ler; mock modda
/// müşteri tarafıyla aynı mock veriden.
final businessOrderRepositoryProvider = Provider<BusinessOrderRepository>((
  ref,
) {
  if (ref.watch(isSupabaseModeProvider)) {
    return SupabaseBusinessOrderRepository(ref.watch(supabaseClientProvider));
  }
  final orders = ref.watch(orderRepositoryProvider);
  if (orders is MockOrderRepository) {
    return MockBusinessOrderRepository(orders: orders);
  }
  throw StateError('Mock modda MockOrderRepository bekleniyordu.');
});

/// İşletme modundaki işletmenin id'si.
final activeBusinessIdProvider = Provider<String?>(
  (ref) => ref.watch(appModeProvider).businessId,
);

String _requireBusinessId(Ref ref) {
  final id = ref.watch(activeBusinessIdProvider);
  if (id == null) throw StateError('İşletme modunda değil.');
  return id;
}

/// Panel verileri `autoDispose`: panele her girişte güncel okunur.
final activeBusinessProvider = FutureProvider.autoDispose<Business?>(
  (ref) => ref
      .watch(businessRepositoryProvider)
      .getBusiness(_requireBusinessId(ref)),
);

final todayBagProvider = FutureProvider.autoDispose<Bag?>((ref) {
  // Gün değişince yeniden okunur: panel gece açık kalırsa dünkü paket
  // "Bitti" olarak kalmasın.
  ref.watch(currentDayProvider);
  return ref
      .watch(businessBagRepositoryProvider)
      .getTodayBag(_requireBusinessId(ref));
});

/// İşletmenin bugünkü siparişleri ("Teslim bekleyenler"): iptaller hariç,
/// bekleyenler önce, sonra teslim saatine göre.
final todayBusinessOrdersProvider = FutureProvider.autoDispose<List<Order>>((
  ref,
) async {
  final today = ref.watch(currentDayProvider);
  final orders = await ref
      .watch(businessOrderRepositoryProvider)
      .getOrders(
        _requireBusinessId(ref),
        from: today,
        to: today.add(const Duration(days: 1)),
      );
  int rank(Order order) => order.isActive ? 0 : 1;
  return [
    for (final order in orders)
      if (!order.status.isCancelled) order,
  ]..sort((a, b) {
    final byStatus = rank(a).compareTo(rank(b));
    return byStatus != 0 ? byStatus : a.pickupStart.compareTo(b.pickupStart);
  });
});

/// Kullanıcının işletme modundaki işletmedeki üyeliği (rol dahil).
final activeMembershipProvider = FutureProvider.autoDispose<MyBusiness?>(
  (ref) => ref
      .watch(businessRepositoryProvider)
      .getMyBusiness(_requireBusinessId(ref)),
);

/// Kullanıcı bu işletmenin sahibi mi? Rol okunana kadar (ve okunamazsa)
/// `false`: sahibe özel bilgiler (kazanç, komisyon) güvenli tarafta gizli
/// kalır.
final isBusinessOwnerProvider = Provider.autoDispose<bool>(
  (ref) =>
      ref.watch(activeMembershipProvider).value?.role == BusinessRole.sahip,
);

/// Bu ayın kazancı (teslim ve gelmedi kalemleri ayrı, komisyon düşülmüş).
/// Yalnızca sahip: çalışanda sunucu çağrısı hiç yapılmaz ve sahip olup GB003
/// gelirse (rol değişimi) `null` döner; kart gizlenir, hata gösterilmez.
final monthlyEarningsProvider = FutureProvider.autoDispose<BusinessEarnings?>((
  ref,
) async {
  final today = ref.watch(currentDayProvider);
  final businessId = _requireBusinessId(ref);
  final membership = await ref.watch(activeMembershipProvider.future);
  if (membership?.role != BusinessRole.sahip) return null;
  try {
    return await ref
        .watch(businessOrderRepositoryProvider)
        .getEarnings(businessId, DateTime(today.year, today.month));
  } on EarningsForbiddenException {
    return null;
  }
});

/// Yeni paket bildirimi gidecek takipçi sayısı.
final notifyFollowerCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref
      .watch(businessRepositoryProvider)
      .getNotifyFollowerCount(_requireBusinessId(ref)),
);

/// Paket açma/düzenleme/adet ekleme. Sonrasında hem panel hem müşteri
/// tarafı (Keşfet, detay) yenilenir.
final businessBagActionsProvider = Provider<BusinessBagActions>(
  BusinessBagActions.new,
);

class BusinessBagActions {
  BusinessBagActions(this._ref);

  final Ref _ref;

  BusinessBagRepository get _repository =>
      _ref.read(businessBagRepositoryProvider);

  void _refresh() {
    _ref
      ..invalidate(todayBagProvider)
      ..invalidate(nearbyBagsProvider)
      ..invalidate(favoriteTodayBagsProvider)
      ..invalidate(bagByIdProvider);
  }

  Future<Bag> publish(String businessId, BagDraft draft) async {
    final bag = await _repository.publishBag(businessId, draft);
    _refresh();
    return bag;
  }

  Future<Bag> update(String bagId, BagDraft draft) async {
    final bag = await _repository.updateBag(bagId, draft);
    _refresh();
    return bag;
  }

  Future<Bag> addQuantity(String bagId, int count) async {
    final bag = await _repository.addQuantity(bagId, count);
    _refresh();
    return bag;
  }

  Future<BagDraft?> copyYesterday(String businessId) =>
      _repository.copyYesterday(businessId);
}
