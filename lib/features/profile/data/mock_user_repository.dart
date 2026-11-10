import '../domain/app_user.dart';
import 'user_repository.dart';

/// Giriş gelene kadar sabit bir kullanıcıyla çalışan, bellekte tutan sahte
/// hesap. Hesap silinince veya çıkış yapılınca oturum kapanır.
class MockUserRepository implements UserRepository {
  MockUserRepository({
    this.delay = const Duration(milliseconds: 300),
    AppUser? user,
    bool signedIn = true,
  }) : _user = signedIn ? (user ?? demoUser) : null;

  static final demoUser = AppUser(
    id: 'user-1',
    fullName: 'Deniz Kaya',
    phone: '+90 532 123 45 67',
    email: 'deniz.kaya@example.com',
    memberSince: DateTime(2026, 10, 3),
  );

  final Duration delay;
  AppUser? _user;

  @override
  Future<AppUser?> getCurrentUser() async {
    await Future<void>.delayed(delay);
    return _user;
  }

  @override
  Future<AppUser> updateProfile({
    required String fullName,
    required String phone,
    required String email,
  }) async {
    await Future<void>.delayed(delay);
    final user = _user;
    if (user == null) throw StateError('Oturum açık değil.');
    return _user = user.copyWith(
      fullName: fullName,
      phone: phone,
      email: email,
    );
  }

  @override
  Future<void> deleteAccount() async {
    await Future<void>.delayed(delay);
    _user = null;
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(delay);
    _user = null;
  }
}
