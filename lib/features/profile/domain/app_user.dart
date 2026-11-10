import '../../../core/utils/turkish_text.dart';

/// Oturum açmış kullanıcı. Supabase'de `auth.users` + `users` tablosu
/// (ad, telefon, e-posta, rol); `id` Supabase Auth kullanıcı kimliğidir.
class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.memberSince,
  });

  final String id;
  final String fullName;

  /// "+90 532 123 45 67" biçiminde (bkz. `ProfileValidators.normalizePhone`).
  final String phone;
  final String email;

  /// Hesabın oluşturulduğu tarih.
  final DateTime memberSince;

  /// Avatardaki baş harfler: "Deniz Kaya" → "DK".
  String get initials => initialsOf(fullName);

  AppUser copyWith({String? fullName, String? phone, String? email}) => AppUser(
    id: id,
    fullName: fullName ?? this.fullName,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    memberSince: memberSince,
  );
}

/// Ad soyaddan en fazla iki baş harf (ilk ve son kelime), Türkçe büyük harf:
/// "Deniz Kaya" → "DK", "ilker can yılmaz" → "İY", "Ece" → "E", "" → "?".
String initialsOf(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'))
    ..removeWhere((word) => word.isEmpty);
  if (words.isEmpty) return '?';
  final letters = words.length == 1 ? [words.first] : [words.first, words.last];
  return letters.map((word) => TurkishText.upper(word[0])).join();
}
