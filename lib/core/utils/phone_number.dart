/// Türkiye cep telefonu yardımcıları. Ulusal biçim: 10 rakam, "5XX XXX XX XX".
abstract final class PhoneNumber {
  /// Girdideki rakamlardan ulusal 10 haneyi çıkarır: baştaki "0" ve "90"
  /// ülke kodu atılır, en fazla 10 hane döner (yapıştırma için).
  /// "0532 123 45 67", "+90 532 123 45 67", "905321234567" → "5321234567".
  static String nationalDigits(String input) {
    var digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    } else if (digits.length > 10 && digits.startsWith('90')) {
      digits = digits.substring(2);
    }
    return digits.length > 10 ? digits.substring(0, 10) : digits;
  }

  /// 10 haneli ve "5" ile başlayan ulusal numara mı?
  static bool isValidNational(String digits) =>
      RegExp(r'^5\d{9}$').hasMatch(digits);

  /// "5321234567" → "+905321234567" (Supabase'e gönderilen E.164 biçimi).
  static String toE164(String nationalDigits) => '+90$nationalDigits';

  /// Kısmi girdi dahil ulusal gruplama: "5321234" → "532 123 4".
  static String groupNational(String digits) {
    const cuts = [3, 6, 8];
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (cuts.contains(i)) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  /// Gösterim: "+90 532 123 45 67". Supabase telefonu '+' olmadan saklar
  /// ("905321234567"); bunu ve diğer yaygın biçimleri kabul eder. Tanınmayan
  /// girdi olduğu gibi döner.
  static String display(String raw) {
    final digits = nationalDigits(raw);
    if (!isValidNational(digits)) return raw;
    return '+90 ${groupNational(digits)}';
  }
}
