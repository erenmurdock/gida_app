/// Kişisel bilgiler formunun doğrulamaları. Hata varsa Türkçe mesaj,
/// geçerliyse `null` döner (`TextFormField.validator` ile uyumlu).
abstract final class ProfileValidators {
  static String? fullName(String? value) =>
      (value ?? '').trim().isEmpty ? 'Ad soyad boş olamaz.' : null;

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@.]{2,}$');

  static String? email(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'E-posta boş olamaz.';
    if (!_email.hasMatch(text)) return 'Geçerli bir e-posta gir.';
    return null;
  }

  static String? phone(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Telefon boş olamaz.';
    if (normalizePhone(text) == null) {
      return 'Geçerli bir cep telefonu gir (05xx xxx xx xx).';
    }
    return null;
  }

  /// Türkiye cep telefonunu "+90 5xx xxx xx xx" biçimine çevirir; geçersizse
  /// `null`. Kabul edilenler: "05321234567", "5321234567", "+90 532 123 45
  /// 67", "0 (532) 123-45-67" vb. SMS ile giriş için yalnızca cep (5xx).
  static String? normalizePhone(String value) {
    if (RegExp(r'[^\d\s()+\-]').hasMatch(value)) return null;
    if (value.contains('+') && !value.trimLeft().startsWith('+90')) {
      return null;
    }
    var digits = value.replaceAll(RegExp(r'\D'), '');
    if (value.trimLeft().startsWith('+90')) {
      digits = digits.substring(2);
    } else if (digits.length == 12 && digits.startsWith('90')) {
      digits = digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length != 10 || !digits.startsWith('5')) return null;
    return '+90 ${digits.substring(0, 3)} ${digits.substring(3, 6)} '
        '${digits.substring(6, 8)} ${digits.substring(8)}';
  }
}
