/// Hesap silme neden yapılamadı.
enum AccountDeletionKind {
  /// GC002: aktif (teslim bekleyen) sipariş var.
  activeOrders,

  /// GC003: tek sahibi olunan onaylı ya da siparişli işletme var.
  ownsBusiness,

  /// GC001, ağ ve diğer her hata.
  failed,
}

/// `delete-account` Edge Function'ının reddi; Türkçe mesajı kullanıcıya
/// gösterilir.
class AccountDeletionException implements Exception {
  const AccountDeletionException(this.kind, {this.count = 0});

  final AccountDeletionKind kind;

  /// `activeOrders` için aktif sipariş, `ownsBusiness` için işletme sayısı;
  /// sunucu sayıyı vermediyse 0 (mesaj sayısız söylenir).
  final int count;

  String get message => switch (kind) {
    AccountDeletionKind.activeOrders =>
      count > 0
          ? 'Teslim bekleyen $count siparişin var. Hesabını silmek için '
                'önce siparişlerini teslim al ya da iptal et.'
          : 'Teslim bekleyen siparişin var. Hesabını silmek için önce '
                'siparişlerini teslim al ya da iptal et.',
    AccountDeletionKind.ownsBusiness =>
      count > 0
          ? 'Tek sahibi olduğun $count işletme var. Hesabını silebilmek için '
                'destek ekibiyle iletişime geç.'
          : 'Tek sahibi olduğun bir işletme var. Hesabını silebilmek için '
                'destek ekibiyle iletişime geç.',
    AccountDeletionKind.failed => 'Hesabın silinemedi. Tekrar dene.',
  };

  @override
  String toString() => 'AccountDeletionException($kind, count: $count)';
}
