import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/domain/order_exception.dart';
import 'package:gida_app/features/orders/domain/order_history_summary.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:gida_app/features/orders/presentation/widgets/active_order_tile.dart';
import 'package:gida_app/features/orders/presentation/widgets/order_status_tag.dart';
import 'package:gida_app/features/orders/presentation/widgets/past_order_tile.dart';

void main() {
  final day = DateTime(2026, 11, 10);
  DateTime at(int h, [int m = 0, int s = 0]) =>
      day.add(Duration(hours: h, minutes: m, seconds: s));

  late DateTime now;
  late MockBagRepository bags;
  late MockOrderRepository orders;

  setUp(() {
    now = at(15);
    bags = MockBagRepository(delay: Duration.zero, clock: () => now);
    orders = MockOrderRepository(
      bags: bags,
      delay: Duration.zero,
      clock: () => now,
    );
  });

  group('geri sayım', () {
    final start = at(19);

    test('saat ve dakika', () {
      expect(Formatters.pickupCountdown(start, at(16, 45)), '2 sa 15 dk sonra');
      expect(Formatters.pickupCountdown(start, at(17)), '2 sa sonra');
      expect(Formatters.pickupCountdown(start, at(17, 59)), '1 sa 1 dk sonra');
    });

    test('1 saatten az kalınca yalnızca dakika', () {
      expect(Formatters.pickupCountdown(start, at(18, 15)), '45 dk sonra');
      expect(Formatters.pickupCountdown(start, at(18)), '1 sa sonra');
    });

    test('dakika yukarı yuvarlanır, "0 dk" görünmez', () {
      expect(Formatters.pickupCountdown(start, at(18, 59, 30)), '1 dk sonra');
      expect(
        Formatters.pickupCountdown(start, at(16, 44, 30)),
        '2 sa 16 dk sonra',
      );
    });

    test('teslim başladıysa', () {
      expect(
        Formatters.pickupCountdown(start, at(19)),
        'Şimdi teslim alabilirsin',
      );
      expect(
        Formatters.pickupCountdown(start, at(19, 40)),
        'Şimdi teslim alabilirsin',
      );
    });
  });

  test('sipariş tarihi: Bugün, Dün, "3 Kasım"', () {
    final now = at(15);
    expect(Formatters.orderDate(at(9), now), 'Bugün');
    expect(Formatters.orderDate(at(-5), now), 'Dün');
    expect(Formatters.orderDate(DateTime(2026, 11, 3, 19), now), '3 Kasım');
    expect(Formatters.orderDate(DateTime(2026, 10, 28, 19), now), '28 Ekim');
    expect(
      Formatters.orderDate(DateTime(2025, 11, 3, 19), now),
      '3 Kasım 2025',
    );
  });

  group('mock geçmiş', () {
    test('son 2 haftaya yayılmış, farklı durumlarda 5 sipariş', () async {
      final past = await orders.getPastOrders();

      expect(past, hasLength(5));
      expect(await orders.getActiveOrders(), isEmpty);
      final statuses = past.map((o) => o.status).toList();
      expect(
        statuses.where((s) => s == OrderStatus.teslimEdildi),
        hasLength(3),
      );
      expect(statuses, contains(OrderStatus.iptalMusteri));
      expect(statuses, contains(OrderStatus.gelmedi));
      expect(past.where((o) => o.canBeRated), hasLength(1));
      for (final order in past) {
        expect(now.difference(order.pickupStart).inDays, lessThanOrEqualTo(14));
      }
      // En yeni üstte.
      final created = past.map((o) => o.createdAt).toList();
      expect(created, [...created]..sort((a, b) => b.compareTo(a)));
    });

    test('tasarruf yalnızca teslim alınanlardan hesaplanır', () async {
      final summary = OrderHistorySummary.fromOrders(
        await orders.getPastOrders(),
      );
      // 1×(240−80) + 1×(270−90) + 2×(180−60)
      expect(summary.bagCount, 4);
      expect(summary.savings, 580);
    });

    test('boş listede özet sıfır', () {
      final summary = OrderHistorySummary.fromOrders(const []);
      expect(summary.bagCount, 0);
      expect(summary.savings, 0);
    });
  });

  group('puanlama', () {
    test('teslim alınmış ve puansız sipariş puanlanır', () async {
      final rated = await orders.rateOrder('order-past-1', 4);
      expect(rated.rating, 4);
      expect(rated.canBeRated, isFalse);
      expect((await orders.getOrderById('order-past-1'))!.rating, 4);
    });

    test('ikinci kez puanlanamaz', () async {
      await orders.rateOrder('order-past-1', 4);
      await expectLater(
        orders.rateOrder('order-past-1', 5),
        throwsA(isA<AlreadyRatedException>()),
      );
      expect((await orders.getOrderById('order-past-1'))!.rating, 4);
    });

    test('teslim alınmamış sipariş puanlanamaz', () async {
      await expectLater(
        orders.rateOrder('order-past-4', 3), // iptal
        throwsA(isA<OrderNotRateableException>()),
      );
      await expectLater(
        orders.rateOrder('order-past-5', 3), // gelmedi
        throwsA(isA<OrderNotRateableException>()),
      );
      final active = await orders.createOrder('bag-1', 1);
      await expectLater(
        orders.rateOrder(active.id, 3),
        throwsA(isA<OrderNotRateableException>()),
      );
    });

    test('puan 1-5 arasında olmalı', () async {
      await expectLater(orders.rateOrder('order-past-1', 0), throwsRangeError);
      await expectLater(orders.rateOrder('order-past-1', 6), throwsRangeError);
      expect((await orders.getOrderById('order-past-1'))!.rating, isNull);
    });

    test('olmayan sipariş', () async {
      await expectLater(
        orders.rateOrder('yok', 3),
        throwsA(isA<OrderNotFoundException>()),
      );
    });
  });

  test('debug teslim siparişi geçmişe taşır', () async {
    final order = await orders.createOrder('bag-1', 1);
    final pickedUp = await orders.debugMarkPickedUp(order.id);

    expect(pickedUp.status, OrderStatus.teslimEdildi);
    expect(await orders.getActiveOrders(), isEmpty);
    expect((await orders.getPastOrders()).first.id, order.id);
  });

  group('satır metinleri', () {
    test('geçmiş satırı ayrıntısı', () async {
      final past = {for (final o in await orders.getPastOrders()) o.id: o};
      expect(
        PastOrderTile.detailsFor(past['order-past-1']!, now),
        'Dün · 1 paket · ${Formatters.price(80)}',
      );
      expect(
        PastOrderTile.detailsFor(past['order-past-4']!, now),
        '1 Kasım · 1 paket · ${Formatters.price(70)} iade edildi',
      );
    });

    test('durum etiketleri', () {
      expect(
        OrderStatusTag.labelFor(OrderStatus.teslimEdildi),
        'Teslim alındı',
      );
      expect(OrderStatusTag.labelFor(OrderStatus.iptalMusteri), 'İptal edildi');
      expect(OrderStatusTag.labelFor(OrderStatus.iptalIsletme), 'İptal edildi');
      expect(OrderStatusTag.labelFor(OrderStatus.gelmedi), 'Teslim alınmadı');
    });

    test('kısa adres', () {
      expect(
        ActiveOrderTile.shortAddress('Moda Caddesi, Kadıköy'),
        'Moda Caddesi',
      );
      expect(ActiveOrderTile.shortAddress('Altıyol'), 'Altıyol');
    });
  });
}
