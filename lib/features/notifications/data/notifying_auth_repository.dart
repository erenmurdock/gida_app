import '../../auth/data/auth_repository.dart';
import '../../auth/domain/signed_in_user.dart';
import 'device_token_repository.dart';
import 'push_service.dart';

/// Çıkışta sırayla: sunucudan token sil (oturum hâlâ geçerli) → FCM token'ı
/// sil → asıl çıkış. Push adımlarının hatası çıkışı ASLA engellemez.
class NotifyingAuthRepository implements AuthRepository {
  NotifyingAuthRepository(this._inner, this._push, this._tokens);

  final AuthRepository _inner;
  final PushService _push;
  final DeviceTokenRepository _tokens;

  @override
  SignedInUser? get currentUser => _inner.currentUser;

  @override
  Stream<SignedInUser?> get authStateChanges => _inner.authStateChanges;

  @override
  Future<void> sendOtp(String e164) => _inner.sendOtp(e164);

  @override
  Future<void> verifyOtp(String e164, String code) =>
      _inner.verifyOtp(e164, code);

  @override
  Future<void> requestPhoneChange(String e164) =>
      _inner.requestPhoneChange(e164);

  @override
  Future<void> verifyPhoneChange(String e164, String code) =>
      _inner.verifyPhoneChange(e164, code);

  @override
  Future<void> signOut() async {
    try {
      final token = await _push.getToken();
      if (token != null) await _tokens.unregister(token);
    } on Object {
      // Ağ/oturum hatası: sunucudaki token en geç 90 günde temizlenir.
    }
    try {
      await _push.deleteToken();
    } on Object {
      // Yerel temizlik başarısızsa da çıkış yapılır.
    }
    await _inner.signOut();
  }
}
