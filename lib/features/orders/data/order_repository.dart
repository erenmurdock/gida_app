import '../domain/order.dart';
import '../domain/pickup_qr.dart';

/// Siparişlerin kaynağı. Supabase'e geçişte yeni bir uygulama yazılır ve
/// yalnızca `orderRepositoryProvider` değiştirilir.
///
/// Tüm metodlar oturumdaki kullanıcı adına çalışır (Supabase'de `auth.uid()`).
abstract interface class OrderRepository {
  /// Paketi rezerve eder ve siparişi `odendi` durumunda oluşturur.
  ///
  /// Hata durumunda `OrderException` alt türlerinden birini fırlatır:
  /// `SoldOutException`, `ReservationClosedException`,
  /// `LimitExceededException`, `BagNotFoundException`.
  Future<Order> createOrder(String bagId, int quantity, {String? paymentId});

  /// Tek bir sipariş; bulunamazsa `null`.
  Future<Order?> getOrderById(String id);

  /// Teslim alınmayı bekleyen siparişler, teslim başlangıcına göre sıralı.
  Future<List<Order>> getActiveOrders();

  /// Teslim edilmiş, iptal edilmiş veya süresi geçmiş siparişler; yeniden
  /// eskiye sıralı.
  Future<List<Order>> getPastOrders();

  /// Müşteri iptali. Süre geçtiyse `CancellationClosedException` fırlatır.
  Future<Order> cancelOrder(String orderId);

  /// Teslim alınmış siparişe 1-5 puan verir (Supabase'de `reviews` kaydı).
  /// Teslim alınmamışsa `OrderNotRateableException`, zaten puanlanmışsa
  /// `AlreadyRatedException`; puan aralık dışındaysa `ArgumentError`.
  Future<Order> rateOrder(String orderId, int rating);

  /// İşletme tarafı: müşterinin QR'ını veya 6 haneli kodunu doğrular ve
  /// siparişi `teslim_edildi` yapar, teslim zamanını kaydeder.
  ///
  /// Bu metod müşteri adına değil, [businessId] işletmesinin üyesi adına
  /// çalışır. GERÇEK SİSTEMDE tüm kontroller Supabase `verify_pickup` RPC'si
  /// içinde, tek transaction'da yapılır: oturumdaki kullanıcının
  /// `business_members` üyeliği, sipariş/kod eşleşmesi, işletme, teslim
  /// günü ve durum; ardından `UPDATE orders SET durum = 'teslim_edildi',
  /// teslim_zamani = now() WHERE id = $1 AND durum = 'odendi'` ve etkilenen
  /// satır sayısı kontrol edilir (aynı kod iki kez teslim edilemez).
  ///
  /// Reddedilirse `PickupException` alt türlerinden birini fırlatır. Teslim
  /// saati henüz başlamadıysa ve [allowEarly] `false` ise
  /// `PickupTooEarlyException` (uyarı) fırlatır; işletme onaylarsa
  /// [allowEarly] `true` ile tekrar çağrılır.
  Future<Order> verifyPickup(
    String businessId,
    PickupInput input, {
    bool allowEarly = false,
  });
}
