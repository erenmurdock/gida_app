import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../bag/domain/bag.dart';
import '../../../bag/domain/bag_category.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../orders/domain/active_order.dart';

/// Yakındaki tüm paketler, mesafeye göre sıralı.
final nearbyBagsProvider = FutureProvider<List<Bag>>((ref) async {
  final bags = await ref.watch(bagRepositoryProvider).getNearbyBags();
  return [...bags]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
});

/// Teslim alınmayı bekleyen sipariş; yoksa `null`.
final activeOrderProvider = FutureProvider<ActiveOrder?>(
  (ref) => ref.watch(bagRepositoryProvider).getActiveOrder(),
);

/// Seçili kategori; `null` = "Tümü".
final selectedCategoryProvider = StateProvider<BagCategory?>((ref) => null);

/// Seçili kategoriye göre süzülmüş paketler.
final filteredBagsProvider = Provider<AsyncValue<List<Bag>>>((ref) {
  final category = ref.watch(selectedCategoryProvider);
  return ref
      .watch(nearbyBagsProvider)
      .whenData(
        (bags) => category == null
            ? bags
            : bags.where((bag) => bag.category == category).toList(),
      );
});

/// "Az önce eklendi": süzülmüş listeden en yeni 3 paket.
final recentBagsProvider = Provider<AsyncValue<List<Bag>>>((ref) {
  return ref.watch(filteredBagsProvider).whenData((bags) {
    final sorted = [...bags]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(3).toList();
  });
});
