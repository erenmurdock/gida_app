/// İşletme başvurusu doğrulamaları. Hata varsa Türkçe mesaj, geçerliyse
/// `null` döner (`TextFormField.validator` ile uyumlu).
abstract final class BusinessValidators {
  static String? required(String? value, String field) =>
      (value ?? '').trim().isEmpty ? '$field boş olamaz.' : null;

  /// Vergi kimlik no (10 hane) veya şahıs işletmesinde T.C. kimlik no
  /// (11 hane). Yalnızca rakam.
  static String? taxNumber(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Vergi kimlik numarası boş olamaz.';
    if (!RegExp(r'^\d{10}$|^\d{11}$').hasMatch(text)) {
      return 'Vergi kimlik numarası 10 veya 11 haneli olmalı.';
    }
    return null;
  }

  static String? iban(String? value) {
    final text = normalizeIban(value ?? '');
    if (text.isEmpty) return 'IBAN boş olamaz.';
    if (!RegExp(r'^TR\d{24}$').hasMatch(text)) {
      return 'IBAN TR ile başlamalı ve 26 karakter olmalı.';
    }
    if (!hasValidIbanChecksum(text)) {
      return 'IBAN numarasını kontrol et, bir rakam yanlış olabilir.';
    }
    return null;
  }

  /// ISO 13616 mod-97 sağlaması: ilk 4 karakter sona alınır, harfler sayıya
  /// çevrilir (A=10 … Z=35) ve sayının 97'ye bölümünden kalan 1 olmalıdır.
  /// Tek rakam hatalarının ve yan yana iki rakamın yer değiştirmesinin
  /// tamamını yakalar. [iban] normalize edilmiş olmalı (boşluksuz, büyük harf).
  static bool hasValidIbanChecksum(String iban) {
    if (iban.length < 5) return false;
    final rearranged = iban.substring(4) + iban.substring(0, 4);
    var remainder = 0;
    for (final unit in rearranged.codeUnits) {
      final int value;
      if (unit >= 0x30 && unit <= 0x39) {
        value = unit - 0x30; // 0-9
      } else if (unit >= 0x41 && unit <= 0x5A) {
        value = unit - 0x41 + 10; // A-Z
      } else {
        return false;
      }
      // Büyük sayıyla uğraşmamak için basamak basamak kalan alınır.
      remainder = (remainder * (value >= 10 ? 100 : 10) + value) % 97;
    }
    return remainder == 1;
  }

  /// Boşlukları siler, büyük harfe çevirir: "tr33 0006 1005 ..." →
  /// "TR330006100...".
  static String normalizeIban(String value) =>
      value.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// Okunması kolay olsun diye dörderli gruplar: "TR33 0006 1005 1978 ...".
  static String formatIban(String iban) {
    final normalized = normalizeIban(iban);
    return [
      for (var i = 0; i < normalized.length; i += 4)
        normalized.substring(
          i,
          i + 4 > normalized.length ? normalized.length : i + 4,
        ),
    ].join(' ');
  }
}
