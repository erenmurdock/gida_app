import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/mock_user_repository.dart';
import '../../data/user_repository.dart';
import '../../domain/app_user.dart';

/// Hesap verisinin kaynağı. Supabase Auth'a geçişte yalnızca burası değişir.
final userRepositoryProvider = Provider<UserRepository>(
  (ref) => MockUserRepository(),
);

/// Oturum açmış kullanıcı; oturum yoksa `null`.
final currentUserProvider = AsyncNotifierProvider<CurrentUser, AppUser?>(
  CurrentUser.new,
);

class CurrentUser extends AsyncNotifier<AppUser?> {
  UserRepository get _repository => ref.read(userRepositoryProvider);

  @override
  Future<AppUser?> build() =>
      ref.watch(userRepositoryProvider).getCurrentUser();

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

  Future<void> deleteAccount() async {
    await _repository.deleteAccount();
    if (ref.mounted) state = const AsyncData(null);
  }

  Future<void> signOut() async {
    await _repository.signOut();
    if (ref.mounted) state = const AsyncData(null);
  }
}
