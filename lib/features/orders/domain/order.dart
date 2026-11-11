import '../../bag/domain/bag.dart';
import '../../bag/domain/bag_category.dart';
import 'order_status.dart';
import 'pickup_qr.dart';

/// Kullanıcının ödemesini yaptığı paket siparişi.
class Order {
  const Order({
    required this.id,
    required this.bagId,
    required this.customerId,
    required this.customerName,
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
    this.pickedUpAt,
  });

  /// Bir kullanıcı aynı işletmenin aynı günkü paketlerinden en fazla bu kadar
  /// alabilir.
  static const maxPerBusinessPerDay = 2;

  final String id;
  final String bagId;

  /// Siparişi veren müşteri (`orders.user_id`) ve adı. İşletme panelinde
  /// "Deniz K." biçiminde gösterilir.
  final String customerId;
  final String customerName;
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

  /// İşletmenin teslimi doğruladığı an (`orders.teslim_zamani`); teslim
  /// edilmediyse `null`.
  final DateTime? pickedUpAt;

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

  /// QR kodun içeriği (`gidaapp:order:<id>:<kod>`, bkz. [PickupQr]);
  /// işletme okutunca sipariş ve kod birlikte doğrulanır.
  String get qrPayload => PickupQr.encode(id, pickupCode);

  Order copyWith({OrderStatus? status, int? rating, DateTime? pickedUpAt}) =>
      Order(
        id: id,
        bagId: bagId,
        customerId: customerId,
        customerName: customerName,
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
        pickedUpAt: pickedUpAt ?? this.pickedUpAt,
      );
}
