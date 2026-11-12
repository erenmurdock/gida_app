/// Paket yazma/işletme RPC'lerinin bilinen hataları (sınıf `GB`, bkz.
/// CLAUDE.md "İşletme RPC'leri"). Mock ve Supabase aynı türleri fırlatır.
sealed class BagWriteException implements Exception {
  const BagWriteException();

  /// Kullanıcıya gösterilecek Türkçe mesaj.
  String get message;

  @override
  String toString() => '$runtimeType';
}

/// GB002 / 42501: işletme yok ya da üye değilsin.
class NotBusinessMemberException extends BagWriteException {
  const NotBusinessMemberException();

  @override
  String get message => 'Bu işletmede yetkin yok.';
}

/// GB008: işletme onaylı değil.
class BusinessNotApprovedException extends BagWriteException {
  const BusinessNotApprovedException();

  @override
  String get message => 'İşletmen henüz onaylanmadı.';
}

/// GB009: teslim günü bugün değil / gün değiştirilemez.
class BagDayException extends BagWriteException {
  const BagDayException();

  @override
  String get message => 'Paket yalnızca bugün için açılır.';
}

/// GB010: teslim bitişi şimdiden sonra olmalı (biten paket düzenlenemez).
class BagEndInPastException extends BagWriteException {
  const BagEndInPastException();

  @override
  String get message => 'Bitiş saati şu andan sonra olmalı.';
}

/// GB011: satış başladı; fiyat ve teslim saatleri değiştirilemez.
class BagLockedAfterSaleException extends BagWriteException {
  const BagLockedAfterSaleException();

  @override
  String get message =>
      'Satış başladı; fiyat ve teslim saatleri değiştirilemez. '
      'Adet artırabilir, açıklamayı düzeltebilirsin.';
}

/// GB012: paket yok.
class BagNotFoundForBusinessException extends BagWriteException {
  const BagNotFoundForBusinessException();

  @override
  String get message => 'Paket bulunamadı.';
}

/// Hata → kullanıcı mesajı (bilinmeyen hata için genel [fallback]).
String bagWriteErrorMessage(Object error, {required String fallback}) =>
    error is BagWriteException ? error.message : fallback;
