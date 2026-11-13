import '../domain/signed_in_user.dart';

/// Oturum yönetimi. Telefon + SMS kodu (OTP) ile giriş.
///
/// Hatalar `AuthFailure` olarak fırlatılır.
abstract interface class AuthRepository {
  /// Açılışta hatırlanan oturum dahil, o anki kimlik; yoksa `null`.
  SignedInUser? get currentUser;

  /// Giriş/çıkış olduğunda yeni kimlik (çıkışta `null`).
  Stream<SignedInUser?> get authStateChanges;

  /// [e164] "+905321234567" biçiminde.
  Future<void> sendOtp(String e164);

  /// Başarılı olursa oturum açılır ve [authStateChanges] yayın yapar.
  Future<void> verifyOtp(String e164, String code);

  /// Oturumlu kullanıcının numarasını değiştirmek için [e164]'e kod gönderir
  /// (aynı çağrı yeniden göndermede de kullanılır). Numara kod doğrulanana
  /// kadar değişmez.
  Future<void> requestPhoneChange(String e164);

  /// [requestPhoneChange] ile gelen kodu doğrular; başarılıysa numara
  /// değişir (oturum aynı kalır).
  Future<void> verifyPhoneChange(String e164, String code);

  Future<void> signOut();
}
