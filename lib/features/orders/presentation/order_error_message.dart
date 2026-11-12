import '../domain/order.dart';
import '../domain/order_exception.dart';
import '../domain/payment.dart';

/// Supabase modunda rezervasyon/ödeme engellendiğinde gösterilen mesaj.
const orderingSoonMessage = 'Sipariş verme yakında.';

/// Sipariş/ödeme hatalarının kullanıcıya gösterilen Türkçe karşılığı.
String orderErrorMessage(Object error) => switch (error) {
  SoldOutException(remaining: 0) => 'Üzgünüz, son paket az önce satıldı.',
  SoldOutException(:final remaining) =>
    'Üzgünüz, yalnızca $remaining paket kaldı. Adedi azaltıp tekrar dene.',
  ReservationClosedException() =>
    'Bu paketin rezervasyon süresi doldu. Teslim bitişinden 30 dakika '
        'öncesine kadar rezervasyon yapılabilir.',
  LimitExceededException(alreadyOrdered: 0) =>
    'Aynı işletmeden günde en fazla ${Order.maxPerBusinessPerDay} paket '
        'alabilirsin.',
  LimitExceededException(:final alreadyOrdered)
      when alreadyOrdered >= Order.maxPerBusinessPerDay =>
    'Bu işletmeden bugün ${Order.maxPerBusinessPerDay} paket aldın; '
        'günlük sınıra ulaştın.',
  LimitExceededException(:final alreadyOrdered) =>
    'Bu işletmeden bugün $alreadyOrdered paket aldın; en fazla '
        '${Order.maxPerBusinessPerDay - alreadyOrdered} paket daha alabilirsin.',
  OrderingUnavailableException() => orderingSoonMessage,
  BagNotFoundException() => 'Bu paket artık satışta değil.',
  CancellationClosedException() =>
    'Ücretsiz iptal süresi doldu; sipariş iptal edilemiyor.',
  OrderNotActiveException() => 'Bu sipariş artık iptal edilemiyor.',
  OrderNotFoundException() => 'Sipariş bulunamadı.',
  OrderNotRateableException() =>
    'Yalnızca teslim aldığın siparişleri puanlayabilirsin.',
  AlreadyRatedException() => 'Bu siparişi zaten puanladın.',
  PaymentException() =>
    'Ödeme alınamadı. Kart bilgilerini kontrol edip tekrar dene.',
  _ => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
};
