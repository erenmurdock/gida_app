import '../domain/order.dart';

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
}
