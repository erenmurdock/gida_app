import '../domain/app_user.dart';

/// Oturum açmış kullanıcının hesabı.
///
/// Supabase'e geçişte: `getCurrentUser` → `auth.currentUser` + `users`
/// satırı; `updateProfile` → `users` güncellemesi (e-posta değişikliği
/// `auth.updateUser` ile doğrulama e-postası, telefon değişikliği SMS
/// doğrulaması ister); `signOut` → `auth.signOut`; `deleteAccount` → kullanıcı
/// ve ilişkili verileri silen bir Edge Function (istemci `auth.users`'ı
/// silemez). Yalnızca `userRepositoryProvider` değiştirilir.
abstract interface class UserRepository {
  /// Oturum yoksa `null`.
  Future<AppUser?> getCurrentUser();

  /// Değerler doğrulanmış ve telefon normalize edilmiş olmalıdır. Oturum
  /// yoksa `StateError` fırlatır.
  Future<AppUser> updateProfile({
    required String fullName,
    required String phone,
    required String email,
  });

  /// Hesabı ve kişisel verileri kalıcı olarak siler, oturumu kapatır.
  Future<void> deleteAccount();

  Future<void> signOut();
}
