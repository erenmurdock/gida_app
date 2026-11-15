import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/supabase/supabase_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';
import '../../data/mock_user_repository.dart';
import '../../data/supabase_user_repository.dart';
import '../../data/user_repository.dart';
import '../../domain/app_user.dart';
import 'location_preference_providers.dart';

/// Hesap verisinin kaynağı: Supabase modunda `users` tablosu, değilse mock.
final userRepositoryProvider = Provider<UserRepository>(
  (ref) => ref.watch(isSupabaseModeProvider)
      ? SupabaseUserRepository(ref.watch(supabaseClientProvider))
      : MockUserRepository(),
);

/// Oturum açmış kullanıcı; oturum yoksa `null`.
final currentUserProvider = AsyncNotifierProvider<CurrentUser, AppUser?>(
  CurrentUser.new,
);

class CurrentUser extends AsyncNotifier<AppUser?> {
  UserRepository get _repository => ref.read(userRepositoryProvider);

  @override
  Future<AppUser?> build() {
    // Giriş/çıkışta (kimlik değişince) profil yeniden okunur.
    ref.watch(authUserProvider.select((user) => user?.id));
    return ref.watch(userRepositoryProvider).getCurrentUser();
  }

  /// Hata olursa fırlatır; durum değişmez.
  Future<void> updateProfile({
    required String fullName,
    required String phone,
    required String email,
  }) async {
    final user = await _repository.updateProfile(
      fullName: fullName,
      phone: phone,
      email: email,
    );
    if (ref.mounted) state = AsyncData(user);
  }

  /// Profili sunucudan yeniden okur (ör. telefon değişikliğinden sonra).
  /// Okuma sürerken önceki değer görünür kalır.
  Future<void> reload() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // Hata durumu `state`te; ekran yeniden deneme sunar.
    }
  }

  Future<void> deleteAccount() async {
    final push = ref.read(pushServiceProvider);
    await _repository.deleteAccount();
    // Mock modda oturum kapanmaz; cihazdaki konum tercihi yine de silinir.
    ref.read(locationPreferenceProvider.notifier).reset();
    // Sunucu verisi cascade silindi; yalnızca cihazdaki FCM token'ı temizlenir.
    try {
      await push.deleteToken();
    } on Object {
      // Silinen hesap için yerel temizlik hatası gösterilmez.
    }
    if (ref.mounted) state = const AsyncData(null);
  }

  Future<void> signOut() async {
    await _repository.signOut();
    if (ref.mounted) state = const AsyncData(null);
  }
}
