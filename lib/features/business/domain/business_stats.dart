import '../../orders/domain/order.dart';
import '../../orders/domain/order_status.dart';

/// İşletmenin [now] ayındaki kazancı: teslim edilen siparişlerin tutarından
/// sipariş anındaki komisyon düşülmüş toplam. İptal ve gelmeyenler sayılmaz
/// ("gelmedi"de ücret iade edilmez ama ödeme akışı 2. aşamada netleşecek).
double monthlyEarnings(Iterable<Order> orders, DateTime now) {
  var total = 0.0;
  for (final order in orders) {
    if (order.status != OrderStatus.teslimEdildi) continue;
    final day = order.pickupStart;
    if (day.year != now.year || day.month != now.month) continue;
    total += order.totalPrice * (1 - order.commissionRate);
  }
  return total;
}

/// Panelde gösterilen müşteri adı: "Deniz Kaya" → "Deniz K.", "Ece" → "Ece".
/// KVKK: işletmeye soyadın tamamı gösterilmez.
String customerShortName(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+'))
    ..removeWhere((word) => word.isEmpty);
  if (words.isEmpty) return 'Müşteri';
  if (words.length == 1) return words.first;
  return '${words.first} ${String.fromCharCode(words.last.runes.first)}.';
}
