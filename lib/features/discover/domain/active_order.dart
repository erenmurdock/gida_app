/// Kullanıcının henüz teslim almadığı siparişin özeti.
class ActiveOrder {
  const ActiveOrder({
    required this.businessName,
    required this.pickupStart,
    required this.pickupEnd,
  });

  final String businessName;
  final DateTime pickupStart;
  final DateTime pickupEnd;
}
