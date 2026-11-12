/// Oturum açmış kimlik (Supabase `auth.users`). Profil bilgisi (ad vb.)
/// `AppUser`'dadır.
class SignedInUser {
  const SignedInUser({required this.id, required this.phone});

  final String id;

  /// Saklanan biçimiyle (Supabase'de '+' olmadan); gösterim için
  /// `PhoneNumber.display`.
  final String phone;

  @override
  bool operator ==(Object other) =>
      other is SignedInUser && other.id == id && other.phone == phone;

  @override
  int get hashCode => Object.hash(id, phone);
}
