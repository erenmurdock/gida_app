import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/utils/clock.dart';
import '../../../business/presentation/providers/business_providers.dart';
import '../../data/bag_repository.dart';
import '../../data/mock_bag_repository.dart';
import '../../domain/bag.dart';

/// Örnek veri kaynağı. Sipariş mock'u da kalan adetleri bunun üzerinden
/// günceller; testlerde bu provider ezilir. Supabase'e geçişte kaldırılır.
final mockBagRepositoryProvider = Provider<MockBagRepository>(
  (ref) => MockBagRepository(
    clock: ref.watch(clockProvider),
    businessLookup: ref.watch(mockBusinessRepositoryProvider).currentBusiness,
  ),
);

/// Paket verisinin kaynağı. Supabase'e geçişte yalnızca burası değişir.
final bagRepositoryProvider = Provider<BagRepository>(
  (ref) => ref.watch(mockBagRepositoryProvider),
);

/// Detay ekranındaki paket; bulunamazsa `null`.
final bagByIdProvider = FutureProvider.family<Bag?, String>(
  (ref, id) => ref.watch(bagRepositoryProvider).getBagById(id),
);

/// Yakındaki tüm paketler, kullanıcının konumuna göre yakından uzağa sıralı
/// (Keşfet, Ara, Favoriler). Konum değişince yeniden sorgulanır; Supabase'de
/// yakınlık RPC'si konumu parametre olarak alır.
final nearbyBagsProvider = FutureProvider<List<Bag>>((ref) async {
  // Gün değişince yeniden sorgulanır (dünkü paketler önbellekte kalmasın).
  ref.watch(currentDayProvider);
  final location = ref.watch(activeLocationProvider);
  final bags = await ref.watch(bagRepositoryProvider).getNearbyBags();
  double distance(Bag bag) => location.distanceKmTo(bag.location);
  return [...bags]..sort((a, b) => distance(a).compareTo(distance(b)));
});
