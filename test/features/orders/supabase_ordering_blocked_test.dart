import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/bag/presentation/bag_detail_screen.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/orders/data/payment_service.dart';
import 'package:gida_app/features/orders/domain/order_exception.dart';
import 'package:gida_app/features/orders/domain/payment.dart';
import 'package:gida_app/features/orders/presentation/order_error_message.dart';
import 'package:gida_app/features/orders/presentation/providers/order_actions.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';

final _now = DateTime(2026, 11, 12, 15);

final _bag = Bag(
  id: '00000000-0000-4000-8000-000000000101',
  businessId: '00000000-0000-4000-8000-000000000001',
  businessName: 'Moda Fırını',
  description: 'Günün ekmekleri',
  category: BagCategory.firin,
  pickupStart: DateTime(2026, 11, 12, 19),
  pickupEnd: DateTime(2026, 11, 12, 20),
  originalPrice: 180,
  price: 60,
  remainingCount: 3,
  createdAt: DateTime(2026, 11, 12, 13),
  address: 'Moda Caddesi, Kadıköy',
  latitude: 40.985,
  longitude: 29.027,
  rating: 4.7,
  reviewCount: 10,
);

class _SpyPayment implements PaymentService {
  int payCalls = 0;

  @override
  PaymentMethod get savedMethod => const PaymentMethod(last4: '4242');

  @override
  Future<PaymentResult> pay(double amount) async {
    payCalls++;
    return const PaymentResult(paymentId: 'p');
  }

  @override
  Future<void> refund(String paymentId) async {}
}

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first.reset();
  });

  test('Supabase modunda checkout ödeme almadan engellenir', () async {
    final payment = _SpyPayment();
    final container = ProviderContainer(
      overrides: [
        isSupabaseModeProvider.overrideWithValue(true),
        paymentServiceProvider.overrideWithValue(payment),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(orderActionsProvider).checkout(bag: _bag, quantity: 1),
      throwsA(isA<OrderingUnavailableException>()),
    );
    expect(payment.payCalls, 0);
    expect(
      orderErrorMessage(const OrderingUnavailableException()),
      'Sipariş verme yakında.',
    );
  });

  testWidgets('Supabase modunda "Rezerve et" ödeme panelini açmaz', (
    tester,
  ) async {
    final payment = _SpyPayment();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isSupabaseModeProvider.overrideWithValue(true),
          clockProvider.overrideWithValue(() => _now),
          paymentServiceProvider.overrideWithValue(payment),
          bagByIdProvider(_bag.id).overrideWith((ref) async => _bag),
        ],
        child: MaterialApp(home: BagDetailScreen(bagId: _bag.id)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rezerve et ve öde'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sipariş verme yakında.'), findsOneWidget);
    expect(payment.payCalls, 0);
  });
}
