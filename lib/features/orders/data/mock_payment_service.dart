import '../domain/payment.dart';
import 'payment_service.dart';

/// Gerçek entegrasyona kadar her ödemeyi başarılı sayan sahte servis.
class MockPaymentService implements PaymentService {
  MockPaymentService({this.delay = const Duration(milliseconds: 1500)});

  final Duration delay;
  int _nextId = 1;

  @override
  PaymentMethod get savedMethod => const PaymentMethod(last4: '4242');

  @override
  Future<PaymentResult> pay(double amount) async {
    await Future<void>.delayed(delay);
    return PaymentResult(paymentId: 'mock-pay-${_nextId++}');
  }

  @override
  Future<void> refund(String paymentId) async {}
}
