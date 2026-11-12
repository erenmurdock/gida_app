import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/utils/clock.dart';
import '../../../business/presentation/providers/business_providers.dart';
import '../../data/bag_repository.dart';
import '../../../../core/supabase/supabase_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/mock_bag_repository.dart';
import '../../data/supabase_bag_repository.dart';
import '../../domain/bag.dart';

/// Örnek veri kaynağı. Sipariş mock'u da kalan adetleri bunun üzerinden
/// günceller; testlerde bu provider ezilir. Supabase'e geçişte kaldırılır.
final mockBagRepositoryProvider = Provider<MockBagRepository>(
  (ref) => MockBagRepository(
    clock: ref.watch(clockProvider),
    businessLookup: ref.watch(mockBusinessRepositoryProvider).currentBusiness,
  ),
);

/// Paket verisinin kaynağı: `DATA_SOURCE=supabase` iken gerçek okuma, yoksa
/// mock. (Sipariş ve işletme paneli hâlâ mock paket deposunu kullanır.)
final bagRepositoryProvider = Provider<BagRepository>(
  (ref) => ref.watch(isSupabaseModeProvider)
      ? SupabaseBagRepository(ref.watch(supabaseClientProvider))
      : ref.watch(mockBagRepositoryProvider),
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
  final bags = await ref
      .watch(bagRepositoryProvider)
      .getNearbyBags(location: location);
  double distance(Bag bag) => location.distanceKmTo(bag.location);
  return [...bags]..sort((a, b) => distance(a).compareTo(distance(b)));
});
