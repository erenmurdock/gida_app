import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/data/payment_service.dart';
import 'package:gida_app/features/orders/domain/order_exception.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:gida_app/features/orders/domain/payment.dart';
import 'package:gida_app/features/orders/presentation/order_error_message.dart';
import 'package:gida_app/features/orders/presentation/providers/order_actions.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:gida_app/features/orders/presentation/widgets/checkout_cancellation_note.dart';
import 'package:gida_app/features/orders/presentation/widgets/order_cancel_section.dart';

/// Ödemeleri ve iadeleri kaydeden sahte servis.
class _RecordingPaymentService implements PaymentService {
  final payments = <double>[];
  final refunds = <String>[];

  @override
  PaymentMethod get savedMethod => const PaymentMethod(last4: '4242');

  @override
  Future<PaymentResult> pay(double amount) async {
    payments.add(amount);
    return PaymentResult(paymentId: 'pay-${payments.length}');
  }

  @override
  Future<void> refund(String paymentId) async => refunds.add(paymentId);
}

void main() {
  final day = DateTime(2026, 11, 10);
  DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));

  // Testler saati ilerletebilsin diye değiştirilebilir.
  late DateTime now;
  late MockBagRepository bags;
  late MockOrderRepository orders;

  setUp(() {
    now = at(15);
    bags = MockBagRepository(delay: Duration.zero, clock: () => now);
    orders = MockOrderRepository(
      bags: bags,
      delay: Duration.zero,
      seedHistory: false,
      clock: () => now,
    );
  });

  group('createOrder', () {
    test('başarılı sipariş: stok düşer, 6 haneli kod üretilir', () async {
      final order = await orders.createOrder('bag-1', 2, paymentId: 'p-1');

      expect(order.status, OrderStatus.odendi);
      expect(order.businessName, 'Moda Fırını');
      expect(order.quantity, 2);
      expect(order.unitPrice, 60);
      expect(order.totalPrice, 120);
      expect(order.originalTotal, 360);
      expect(order.savings, 240);
      expect(order.paymentId, 'p-1');
      expect(order.pickupCode, matches(RegExp(r'^\d{6}$')));
      expect(order.cancellationDeadline, at(17));
      expect(order.qrPayload, contains(order.pickupCode));
      expect(order.qrPayload, contains(order.id));
      expect(order.createdAt, now);

      expect(bags.currentBag('bag-1')!.remainingCount, 1);
      expect(await orders.getOrderById(order.id), isNotNull);
      expect(await orders.getActiveOrders(), [order]);
      expect(await orders.getPastOrders(), isEmpty);
    });

    test('tükenmiş paket SoldOut fırlatır', () async {
      await expectLater(
        orders.createOrder('bag-8', 1),
        throwsA(
          isA<SoldOutException>().having((e) => e.remaining, 'remaining', 0),
        ),
      );
    });

    test('kalandan fazla adet SoldOut fırlatır, stok değişmez', () async {
      // bag-2'de 1 paket kaldı.
      await expectLater(
        orders.createOrder('bag-2', 2),
        throwsA(
          isA<SoldOutException>().having((e) => e.remaining, 'remaining', 1),
        ),
      );
      expect(bags.currentBag('bag-2')!.remainingCount, 1);
    });

    test('son paketi başkası alınca SoldOut fırlatır', () async {
      expect(bags.tryReserve('bag-2', 1), isTrue);
      await expectLater(
        orders.createOrder('bag-2', 1),
        throwsA(isA<SoldOutException>()),
      );
    });

    test('teslim bitişine 30 dk kala ReservationClosed fırlatır', () async {
      now = at(19, 30);
      await expectLater(
        orders.createOrder('bag-1', 1),
        throwsA(isA<ReservationClosedException>()),
      );
      expect(bags.currentBag('bag-1')!.remainingCount, 3);
    });

    test('aynı işletmeden günde 2 paketten fazlası LimitExceeded', () async {
      await orders.createOrder('bag-1', 1);
      await expectLater(
        orders.createOrder('bag-1', 2),
        throwsA(
          isA<LimitExceededException>().having(
            (e) => e.alreadyOrdered,
            'alreadyOrdered',
            1,
          ),
        ),
      );
      expect(bags.currentBag('bag-1')!.remainingCount, 2);

      // 2. paket hâlâ alınabilir, 3. alınamaz.
      await orders.createOrder('bag-1', 1);
      await expectLater(
        orders.createOrder('bag-1', 1),
        throwsA(isA<LimitExceededException>()),
      );
    });

    test('farklı işletmeler sınırı paylaşmaz', () async {
      await orders.createOrder('bag-1', 2);
      final other = await orders.createOrder('bag-3', 2);
      expect(other.status, OrderStatus.odendi);
    });

    test('iptal edilen sipariş sınıra sayılmaz', () async {
      final first = await orders.createOrder('bag-1', 2);
      await orders.cancelOrder(first.id);
      final second = await orders.createOrder('bag-1', 2);
      expect(second.quantity, 2);
    });

    test('olmayan paket BagNotFound fırlatır', () async {
      await expectLater(
        orders.createOrder('yok', 1),
        throwsA(isA<BagNotFoundException>()),
      );
    });
  });

  group('cancelOrder', () {
    test('süresinde iptal: durum iptalMusteri, stok geri gelir', () async {
      final order = await orders.createOrder('bag-1', 2);
      now = at(16, 59);

      final cancelled = await orders.cancelOrder(order.id);

      expect(cancelled.status, OrderStatus.iptalMusteri);
      expect(bags.currentBag('bag-1')!.remainingCount, 3);
      expect(await orders.getActiveOrders(), isEmpty);
      expect((await orders.getPastOrders()).single.id, order.id);
    });

    test(
      'süre geçince CancellationClosed fırlatır, sipariş değişmez',
      () async {
        final order = await orders.createOrder('bag-1', 1);
        now = at(17);

        await expectLater(
          orders.cancelOrder(order.id),
          throwsA(isA<CancellationClosedException>()),
        );
        expect(
          (await orders.getOrderById(order.id))!.status,
          OrderStatus.odendi,
        );
        expect(bags.currentBag('bag-1')!.remainingCount, 2);
      },
    );

    test('iptal edilmiş sipariş tekrar iptal edilemez', () async {
      final order = await orders.createOrder('bag-1', 1);
      await orders.cancelOrder(order.id);
      await expectLater(
        orders.cancelOrder(order.id),
        throwsA(isA<OrderNotActiveException>()),
      );
      expect(bags.currentBag('bag-1')!.remainingCount, 3);
    });
  });

  group('aktif / geçmiş siparişler', () {
    test('aktifler en yakın teslim saatine göre sıralı', () async {
      final later = await orders.createOrder('bag-4', 1); // 21:00
      final early = await orders.createOrder('bag-6', 1); // 17:00
      expect((await orders.getActiveOrders()).map((o) => o.id), [
        early.id,
        later.id,
      ]);
    });

    test('teslim penceresi kapanan sipariş aktiflerden düşer', () async {
      await orders.createOrder('bag-6', 1); // 17:00–18:00
      now = at(18);
      expect(await orders.getActiveOrders(), isEmpty);
      expect(await orders.getPastOrders(), hasLength(1));
    });
  });

  group('OrderActions', () {
    late _RecordingPaymentService payments;
    late ProviderContainer container;

    setUp(() {
      payments = _RecordingPaymentService();
      container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          mockBagRepositoryProvider.overrideWithValue(bags),
          orderRepositoryProvider.overrideWithValue(orders),
          paymentServiceProvider.overrideWithValue(payments),
        ],
      );
      addTearDown(container.dispose);
    });

    test('önce ödeme alır, sonra siparişi oluşturur', () async {
      final bag = bags.currentBag('bag-1')!;
      final order = await container
          .read(orderActionsProvider)
          .checkout(bag: bag, quantity: 2);

      expect(payments.payments, [120]);
      expect(order.paymentId, 'pay-1');
      expect(payments.refunds, isEmpty);
      expect(await container.read(activeOrdersProvider.future), hasLength(1));
      expect(container.read(nextActiveOrderProvider).value?.id, order.id);
    });

    test('sipariş oluşturulamazsa ödemeyi iade eder', () async {
      final bag = bags.currentBag('bag-2')!;
      bags.tryReserve('bag-2', 1); // Son paketi başkası aldı.

      await expectLater(
        container.read(orderActionsProvider).checkout(bag: bag, quantity: 1),
        throwsA(isA<SoldOutException>()),
      );
      expect(payments.refunds, ['pay-1']);
    });
  });

  group('metinler', () {
    test('hata mesajları Türkçe ve anlaşılır', () {
      expect(
        orderErrorMessage(const SoldOutException(remaining: 0)),
        'Üzgünüz, son paket az önce satıldı.',
      );
      expect(
        orderErrorMessage(const LimitExceededException(alreadyOrdered: 1)),
        'Bu işletmeden bugün 1 paket aldın; en fazla 1 paket daha '
        'alabilirsin.',
      );
      expect(
        orderErrorMessage(const CancellationClosedException()),
        contains('Ücretsiz iptal süresi doldu'),
      );
      expect(
        orderErrorMessage(const PaymentException()),
        startsWith('Ödeme alınamadı'),
      );
    });

    test('ödeme özeti iptal notu', () {
      final bag = bags.currentBag('bag-1')!;
      expect(
        CheckoutCancellationNote.textFor(bag, at(15)),
        "Bugün 17:00'ye kadar ücretsiz iptal edebilirsin. "
        'Sonrasında ve gelmezsen ücret iade edilmez.',
      );
      expect(
        CheckoutCancellationNote.textFor(bag, at(17, 30)),
        startsWith('Bu sipariş için ücretsiz iptal süresi doldu.'),
      );
    });

    test('iptal butonu son saati', () async {
      final order = await orders.createOrder('bag-1', 1);
      expect(OrderCancelSection.deadlineText(order, at(15)), "17:00'ye kadar");
      expect(
        OrderCancelSection.deadlineText(order, at(15).subtract(oneDay)),
        "Yarın 17:00'ye kadar",
      );
    });

    test('teslim kodu ikiye bölünür', () {
      expect(Formatters.pickupCode('482913'), '482 913');
      expect(Formatters.pickupCode('012345'), '012 345');
    });
  });
}

const oneDay = Duration(days: 1);
