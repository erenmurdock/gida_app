import '../domain/signed_in_user.dart';
import 'auth_repository.dart';

/// Mock mod: her zaman `user-1` ile girişli. Giriş akışı yoktur; çıkış
/// etkisizdir (veri kaynağı mock iken oturum kapatılmaz).
class MockAuthRepository implements AuthRepository {
  static const user = SignedInUser(id: 'user-1', phone: '905321234567');

  @override
  SignedInUser? get currentUser => user;

  @override
  Stream<SignedInUser?> get authStateChanges => const Stream.empty();

  @override
  Future<void> sendOtp(String e164) async {}

  @override
  Future<void> verifyOtp(String e164, String code) async {}

  @override
  Future<void> requestPhoneChange(String e164) async {}

  @override
  Future<void> verifyPhoneChange(String e164, String code) async {}

  @override
  Future<void> signOut() async {}
}
