import '../domain/payment.dart';

/// Uygulama içi ödeme. 2. aşamada iyzico veya PayTR (pazar yeri / alt üye
/// işyeri modeli) ile gerçek bir uygulama yazılır ve yalnızca
/// `paymentServiceProvider` değiştirilir. Kart bilgisi uygulamada tutulmaz;
/// sağlayıcının saklı kart (token) altyapısı kullanılır.
abstract interface class PaymentService {
  /// Kullanıcının kayıtlı ödeme yöntemi.
  PaymentMethod get savedMethod;

  /// [amount] TL çeker. Başarısızsa `PaymentException` fırlatır.
  Future<PaymentResult> pay(double amount);

  /// Ödeme alındıktan sonra sipariş oluşturulamazsa ücreti iade eder.
  Future<void> refund(String paymentId);
}
