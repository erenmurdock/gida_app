import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../data/bag_repository.dart';
import '../../data/mock_bag_repository.dart';
import '../../domain/bag.dart';

/// Örnek veri kaynağı. Sipariş mock'u da kalan adetleri bunun üzerinden
/// günceller; testlerde bu provider ezilir. Supabase'e geçişte kaldırılır.
final mockBagRepositoryProvider = Provider<MockBagRepository>(
  (ref) => MockBagRepository(clock: ref.watch(clockProvider)),
);

/// Paket verisinin kaynağı. Supabase'e geçişte yalnızca burası değişir.
final bagRepositoryProvider = Provider<BagRepository>(
  (ref) => ref.watch(mockBagRepositoryProvider),
);

/// Detay ekranındaki paket; bulunamazsa `null`.
final bagByIdProvider = FutureProvider.family<Bag?, String>(
  (ref, id) => ref.watch(bagRepositoryProvider).getBagById(id),
);

/// Yakındaki tüm paketler, mesafeye göre sıralı (Keşfet ve Favoriler).
final nearbyBagsProvider = FutureProvider<List<Bag>>((ref) async {
  final bags = await ref.watch(bagRepositoryProvider).getNearbyBags();
  return [...bags]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
});
