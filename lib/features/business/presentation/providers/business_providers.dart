import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../profile/presentation/providers/user_providers.dart';
import '../../data/business_repository.dart';
import '../../../../core/supabase/supabase_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/mock_business_repository.dart';
import '../../data/supabase_business_repository.dart';
import '../../domain/business.dart';
import '../../domain/business_member.dart';

/// Örnek işletme verisi. Paket mock'u işletme bilgisini buradan alır;
/// testlerde ezilir. Supabase'e geçişte kaldırılır.
final mockBusinessRepositoryProvider = Provider<MockBusinessRepository>(
  (ref) => MockBusinessRepository(clock: ref.watch(clockProvider)),
);

/// İşletme verisinin kaynağı: Supabase modunda yalnızca müşteri tarafı okuma
/// gerçek (`business_listings`); üyelik/başvuru henüz bağlı değil.
final businessRepositoryProvider = Provider<BusinessRepository>(
  (ref) => ref.watch(isSupabaseModeProvider)
      ? SupabaseBusinessRepository(ref.watch(supabaseClientProvider))
      : ref.watch(mockBusinessRepositoryProvider),
);

/// Tek işletme (önbellekte kalır; favoriden çıkarıp geri alınca beklenmez).
final businessByIdProvider = FutureProvider.family<Business?, String>(
  (ref, id) => ref.watch(businessRepositoryProvider).getBusinessById(id),
);

/// Oturumdaki kullanıcının üyesi olduğu işletmeler; başvuru onaylanınca
/// kendiliğinden güncellenir.
final myBusinessesProvider = StreamProvider<List<MyBusiness>>((ref) async* {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) {
    yield const [];
    return;
  }
  yield* ref.watch(businessRepositoryProvider).watchMyBusinesses(user.id);
});

/// Profil'deki işletme kartının durumu.
sealed class BusinessEntry {
  const BusinessEntry();
}

/// Onaylı işletmesi yok: başvuru yapabilir.
class NoBusiness extends BusinessEntry {
  const NoBusiness();
}

/// Başvurusu inceleniyor.
class PendingBusiness extends BusinessEntry {
  const PendingBusiness(this.business);

  final Business business;
}

/// Onaylı işletmesi var: işletme moduna geçebilir.
class ApprovedBusiness extends BusinessEntry {
  const ApprovedBusiness(this.business);

  final Business business;
}

/// Onaylı işletme önce (birden fazlaysa ilki; işletme seçici sonra
/// eklenecek), yoksa bekleyen başvuru, o da yoksa başvuru. Reddedilen
/// başvurudan sonra yeniden başvurulabilir.
final businessEntryProvider = Provider<AsyncValue<BusinessEntry>>(
  (ref) => ref.watch(myBusinessesProvider).whenData((businesses) {
    for (final my in businesses) {
      if (my.business.isApproved) return ApprovedBusiness(my.business);
    }
    for (final my in businesses) {
      if (my.business.status == BusinessStatus.beklemede) {
        return PendingBusiness(my.business);
      }
    }
    return const NoBusiness();
  }),
);
