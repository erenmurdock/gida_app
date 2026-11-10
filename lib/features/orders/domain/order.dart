import 'dart:convert';

import '../../bag/domain/bag.dart';
import '../../bag/domain/bag_category.dart';
import 'order_status.dart';

/// Kullanıcının ödemesini yaptığı paket siparişi.
class Order {
  const Order({
    required this.id,
    required this.bagId,
    required this.businessId,
    required this.businessName,
    required this.category,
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
    this.rating,
  });

  /// Bir kullanıcı aynı işletmenin aynı günkü paketlerinden en fazla bu kadar
  /// alabilir.
  static const maxPerBusinessPerDay = 2;

  final String id;
  final String bagId;
  final String businessId;
  final String businessName;

  /// Paketin kategorisi (listede ikon için).
  final BagCategory category;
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

  /// Teslimden sonra verilen 1-5 puan; `null` = puanlanmadı.
  /// Supabase'de `reviews.puan` sütunundan gelir.
  final int? rating;

  static const minRating = 1;
  static const maxRating = 5;

  /// Ücretsiz iptalin son anı: teslim başlangıcından 2 saat önce.
  DateTime get cancellationDeadline =>
      pickupStart.subtract(Bag.freeCancellationWindow);

  /// Ödenmiş ve henüz teslim alınmamış.
  bool get isActive => status == OrderStatus.odendi;

  bool canCancelForFree(DateTime now) =>
      isActive && now.isBefore(cancellationDeadline);

  /// Teslim alınmış ve henüz puanlanmamış.
  bool get canBeRated => status == OrderStatus.teslimEdildi && rating == null;

  /// Kurtarılan değer: indirimsiz toplam − ödenen.
  double get savings => originalTotal - totalPrice;

  /// QR kodun içeriği; işletme okutunca sipariş ve kod birlikte doğrulanır.
  String get qrPayload => jsonEncode({'orderId': id, 'pickupCode': pickupCode});

  Order copyWith({OrderStatus? status, int? rating}) => Order(
    id: id,
    bagId: bagId,
    businessId: businessId,
    businessName: businessName,
    category: category,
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
    rating: rating ?? this.rating,
  );
}
