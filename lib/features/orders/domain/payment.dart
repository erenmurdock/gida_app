/// Kullanıcının kayıtlı ödeme yöntemi.
class PaymentMethod {
  const PaymentMethod({required this.last4});

  /// Kart numarasının son 4 hanesi.
  final String last4;

  /// "Kart •••• 4242".
  String get label => 'Kart •••• $last4';
}

/// Başarılı ödemenin sonucu.
class PaymentResult {
  const PaymentResult({required this.paymentId});

  /// Ödeme sağlayıcısındaki işlem numarası (`orders.odeme_id`).
  final String paymentId;
}

/// Ödeme alınamadı (kart reddi, bağlantı hatası vb.).
class PaymentException implements Exception {
  const PaymentException([this.reason]);

  final String? reason;
}
