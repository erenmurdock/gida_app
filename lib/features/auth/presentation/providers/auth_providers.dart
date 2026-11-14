import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/supabase/supabase_providers.dart';
import '../../data/auth_repository.dart';
import '../../data/mock_auth_repository.dart';
import '../../../notifications/data/notifying_auth_repository.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';
import '../../data/supabase_auth_repository.dart';
import '../../domain/signed_in_user.dart';

/// Oturum kaynağı: `DATA_SOURCE=supabase` iken gerçek giriş, yoksa her zaman
/// girişli mock. Testlerde sahte repository ile ezilir.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return switch (ref.watch(dataSourceProvider)) {
    // Çıkışta önce push token'ı temizlenir (NotifyingAuthRepository).
    DataSource.supabase => NotifyingAuthRepository(
      SupabaseAuthRepository(ref.watch(supabaseClientProvider)),
      ref.watch(pushServiceProvider),
      ref.watch(deviceTokenRepositoryProvider),
    ),
    DataSource.mock => MockAuthRepository(),
  };
});

/// Mevcut kimlik; oturum yoksa `null`. İlk değer senkron (açılışta oturum
/// hatırlanır), sonra giriş/çıkışla güncellenir.
final authUserProvider = NotifierProvider<AuthUserNotifier, SignedInUser?>(
  AuthUserNotifier.new,
);

class AuthUserNotifier extends Notifier<SignedInUser?> {
  @override
  SignedInUser? build() {
    final repository = ref.watch(authRepositoryProvider);
    final subscription = repository.authStateChanges.listen(
      (user) => state = user,
    );
    ref.onDispose(subscription.cancel);
    return repository.currentUser;
  }
}

/// Giriş akışı yalnızca gerçek (Supabase) modda vardır.
final isSupabaseModeProvider = Provider<bool>(
  (ref) => ref.watch(dataSourceProvider) == DataSource.supabase,
);
