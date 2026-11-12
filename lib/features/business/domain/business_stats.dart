import '../../orders/domain/order.dart';
import '../../orders/domain/order_status.dart';
import 'business_earnings.dart';

/// [month] ayının (ayın ilk günü) kazancı; sunucudaki `business_earnings`
/// kuralıyla AYNI: teslim edilenler ve gelinmeyenler (ödeme online ve alınmış
/// varsayılır; mock'ta teslimde ödeme yok) komisyon düşülerek sayılır, iptaller
/// sayılmaz. Ay, teslim başlangıcının ayıdır (sunucuda `bags.tarih`).
BusinessEarnings computeEarnings(Iterable<Order> orders, DateTime month) {
  var deliveredOrders = 0, deliveredBags = 0;
  var deliveredGross = 0.0, deliveredNet = 0.0;
  var noShowOrders = 0, noShowBags = 0;
  var noShowGross = 0.0, noShowNet = 0.0;
  for (final order in orders) {
    final day = order.pickupStart;
    if (day.year != month.year || day.month != month.month) continue;
    final net = order.totalPrice * (1 - order.commissionRate);
    switch (order.status) {
      case OrderStatus.teslimEdildi:
        deliveredOrders++;
        deliveredBags += order.quantity;
        deliveredGross += order.totalPrice;
        deliveredNet += net;
      case OrderStatus.gelmedi:
        noShowOrders++;
        noShowBags += order.quantity;
        noShowGross += order.totalPrice;
        noShowNet += net;
      case OrderStatus.odendi:
      case OrderStatus.iptalMusteri:
      case OrderStatus.iptalIsletme:
        break;
    }
  }
  return BusinessEarnings(
    month: DateTime(month.year, month.month),
    delivered: EarningsLine(
      orderCount: deliveredOrders,
      bagCount: deliveredBags,
      gross: deliveredGross,
      net: deliveredNet,
    ),
    noShow: EarningsLine(
      orderCount: noShowOrders,
      bagCount: noShowBags,
      gross: noShowGross,
      net: noShowNet,
    ),
  );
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
