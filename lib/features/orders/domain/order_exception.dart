/// Sipariş oluşturma / iptal sırasında iş kuralı ihlalleri.
///
/// Supabase'de bunlar RPC'nin döndürdüğü hata kodlarından üretilir.
sealed class OrderException implements Exception {
  const OrderException();
}

/// Sipariş verme bu veri kaynağında henüz yok (Supabase modunda sipariş
/// RPC'leri yazılana kadar).
final class OrderingUnavailableException extends OrderException {
  const OrderingUnavailableException();
}

/// Paket bulunamadı veya satıştan kaldırıldı.
final class BagNotFoundException extends OrderException {
  const BagNotFoundException();
}

/// İstenen adet kadar paket kalmadı.
final class SoldOutException extends OrderException {
  const SoldOutException({required this.remaining});

  /// Şu an kalan adet (0 = tamamen tükendi).
  final int remaining;
}

/// Rezervasyon süresi (teslim bitişinden 30 dk önce) doldu.
final class ReservationClosedException extends OrderException {
  const ReservationClosedException();
}

/// Kullanıcı aynı işletmeden aynı gün için sınırdan fazla paket istiyor.
final class LimitExceededException extends OrderException {
  const LimitExceededException({required this.alreadyOrdered});

  /// Kullanıcının o işletmeden o gün için zaten aldığı adet.
  final int alreadyOrdered;
}

final class OrderNotFoundException extends OrderException {
  const OrderNotFoundException();
}

/// Sipariş artık aktif değil (teslim edilmiş, iptal edilmiş vb.).
final class OrderNotActiveException extends OrderException {
  const OrderNotActiveException();
}

/// Ücretsiz iptal süresi (teslim başlangıcından 2 saat önce) doldu.
final class CancellationClosedException extends OrderException {
  const CancellationClosedException();
}

/// Yalnızca teslim alınmış siparişler puanlanabilir.
final class OrderNotRateableException extends OrderException {
  const OrderNotRateableException();
}

/// Sipariş zaten puanlanmış.
final class AlreadyRatedException extends OrderException {
  const AlreadyRatedException();
}
