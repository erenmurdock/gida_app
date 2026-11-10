import 'dart:convert';

import '../../bag/domain/bag.dart';
import 'order_status.dart';

/// Kullanıcının ödemesini yaptığı paket siparişi.
class Order {
  const Order({
    required this.id,
    required this.bagId,
    required this.businessId,
    required this.businessName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.pickupStart,
    required this.pickupEnd,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.originalTotal,
    required this.commissionRate,
    required this.status,
    required this.pickupCode,
    required this.createdAt,
    this.paymentId,
  });

  /// Bir kullanıcı aynı işletmenin aynı günkü paketlerinden en fazla bu kadar
  /// alabilir.
  static const maxPerBusinessPerDay = 2;

  final String id;
  final String bagId;
  final String businessId;
  final String businessName;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime pickupStart;
  final DateTime pickupEnd;
  final int quantity;
  final double unitPrice;
  final double totalPrice;

  /// Paketlerin indirimsiz toplam değeri.
  final double originalTotal;

  /// Sipariş anındaki komisyon oranı (işletmenin güncel oranından kopyalanır).
  final double commissionRate;
  final OrderStatus status;

  /// İşletmeye gösterilen 6 haneli teslim kodu.
  final String pickupCode;
  final DateTime createdAt;

  /// Ödeme sağlayıcısındaki işlem numarası (`orders.odeme_id`).
  final String? paymentId;

  /// Ücretsiz iptalin son anı: teslim başlangıcından 2 saat önce.
  DateTime get cancellationDeadline =>
      pickupStart.subtract(Bag.freeCancellationWindow);

  /// Ödenmiş ve henüz teslim alınmamış.
  bool get isActive => status == OrderStatus.odendi;

  bool canCancelForFree(DateTime now) =>
      isActive && now.isBefore(cancellationDeadline);

  /// Kurtarılan değer: indirimsiz toplam − ödenen.
  double get savings => originalTotal - totalPrice;

  /// QR kodun içeriği; işletme okutunca sipariş ve kod birlikte doğrulanır.
  String get qrPayload => jsonEncode({'orderId': id, 'pickupCode': pickupCode});

  Order copyWith({OrderStatus? status}) => Order(
    id: id,
    bagId: bagId,
    businessId: businessId,
    businessName: businessName,
    address: address,
    latitude: latitude,
    longitude: longitude,
    pickupStart: pickupStart,
    pickupEnd: pickupEnd,
    quantity: quantity,
    unitPrice: unitPrice,
    totalPrice: totalPrice,
    originalTotal: originalTotal,
    commissionRate: commissionRate,
    status: status ?? this.status,
    pickupCode: pickupCode,
    createdAt: createdAt,
    paymentId: paymentId,
  );
}
