/// Başvuru formundaki alanlar; [dbName] `apply_business` GB005 hatasının
/// `detail.alan` değeridir.
enum ApplicationField {
  name('ad', 'İşletme adı geçersiz. Kontrol edip tekrar dene.', 0),
  category('kategori', 'Kategori geçersiz. Yeniden seç.', 0),
  address('adres', 'Adres geçersiz. Açık adresi kontrol et.', 0),
  location(
    'konum',
    'Konum geçersiz. Haritada işletmenin yerini yeniden işaretle.',
    0,
  ),
  ownerName(
    'yetkili_ad',
    'Yetkili ad soyad geçersiz. Kontrol edip tekrar dene.',
    1,
  ),
  taxNumber('vergi_no', 'Vergi kimlik numarası 10 veya 11 haneli olmalı.', 1),
  iban('iban', 'IBAN geçersiz. Kontrol edip tekrar dene.', 1);

  const ApplicationField(this.dbName, this.message, this.step);

  final String dbName;

  /// Alanın altında gösterilen Türkçe mesaj.
  final String message;

  /// Alanın bulunduğu başvuru adımı (0 tabanlı).
  final int step;

  static ApplicationField? fromDb(String? name) {
    for (final field in values) {
      if (field.dbName == name) return field;
    }
    return null;
  }
}

/// `apply_business` RPC'sinin bilinen hataları (GB005, GB006).
sealed class ApplicationException implements Exception {
  const ApplicationException();

  /// Kullanıcıya gösterilecek Türkçe mesaj.
  String get message;

  @override
  String toString() => '$runtimeType';
}

/// GB005: sunucu doğrulaması [field] alanını reddetti; form alanın altında
/// gösterir.
class ApplicationFieldException extends ApplicationException {
  const ApplicationFieldException(this.field);

  final ApplicationField field;

  @override
  String get message => field.message;
}

/// GB006 `neden = bekleyen`: inceleme bekleyen başka başvuru var.
class ApplicationPendingException extends ApplicationException {
  const ApplicationPendingException();

  @override
  String get message =>
      'İnceleme bekleyen bir başvurun zaten var. Sonuçlanınca yeni başvuru '
      'yapabilirsin.';
}

/// GB006 `neden = sinir`: 24 saatte en fazla 3 başvuru.
class ApplicationRateLimitException extends ApplicationException {
  const ApplicationRateLimitException();

  @override
  String get message =>
      'Çok fazla başvuru yaptın. Biraz bekleyip tekrar dene (24 saatte en '
      'fazla 3 başvuru).';
}
