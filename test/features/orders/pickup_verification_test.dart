import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/business/presentation/pickup_error_message.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:gida_app/features/orders/domain/pickup_exception.dart';
import 'package:gida_app/features/orders/domain/pickup_qr.dart';

/// Moda Fırını (`biz-1`) bugünkü paketi `bag-1`: 19:00–20:00.
/// Örnek siparişler: "Mert Aksoy" bekliyor (418207), "Selin Yıldız" teslim
/// edildi (552318).
void main() {
  final today = DateTime.now();
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(today.year, today.month, today.day, hour, minute);

  late DateTime now;
  late MockBagRepository bags;
  late MockOrderRepository orders;

  setUp(() {
    now = at(19, 30);
    bags = MockBagRepository(clock: () => now, delay: Duration.zero);
    orders = MockOrderRepository(
      bags: bags,
      clock: () => now,
      delay: Duration.zero,
    );
  });

  String mertQr() => orders
      .ordersOfBusiness('biz-1')
      .firstWhere((order) => order.pickupCode == '418207')
      .qrPayload;

  group('QR içeriği', () {
    test('biçim gidaapp:order:<id>:<kod>', () {
      expect(
        PickupQr.encode('order-7', '012345'),
        'gidaapp:order:order-7:012345',
      );
      final parsed = PickupQr.parse('gidaapp:order:order-7:012345');
      expect(parsed?.orderId, 'order-7');
      expect(parsed?.pickupCode, '012345');
    });

    test('bozuk içerik çözülmez', () {
      for (final bad in [
        '',
        '{"orderId":"order-7","pickupCode":"012345"}',
        'gidaapp:order:order-7',
        'gidaapp:order::012345',
        'gidaapp:order:order-7:12345',
        'gidaapp:order:order-7:abcdef',
        'baska:order:order-7:012345',
      ]) {
        expect(PickupQr.parse(bad), isNull, reason: bad);
      }
    });
  });

  group('verifyPickup', () {
    test('QR ile teslim: durum ve teslim zamanı kaydedilir', () async {
      final order = await orders.verifyPickup('biz-1', QrPickupInput(mertQr()));
      expect(order.customerName, 'Mert Aksoy');
      expect(order.status, OrderStatus.teslimEdildi);
      expect(order.pickedUpAt, now);
      final stored = orders
          .ordersOfBusiness('biz-1')
          .firstWhere((o) => o.id == order.id);
      expect(stored.status, OrderStatus.teslimEdildi);
    });

    test('elle 6 haneli kodla teslim', () async {
      final order = await orders.verifyPickup(
        'biz-1',
        const CodePickupInput('418207'),
      );
      expect(order.status, OrderStatus.teslimEdildi);
    });

    test('aynı kod iki kez teslim edilemez', () async {
      await orders.verifyPickup('biz-1', const CodePickupInput('418207'));
      now = at(19, 45);
      final error = await orders
          .verifyPickup('biz-1', QrPickupInput(mertQr()))
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(error, isA<AlreadyPickedUpException>());
      expect(
        pickupErrorMessage(error!),
        "Bu sipariş saat 19:30'da teslim edildi.",
      );
    });

    test('kod bulunamadı', () async {
      for (final input in [
        const CodePickupInput('000001'),
        const CodePickupInput('12a456'),
        const QrPickupInput('rastgele metin'),
        // Doğru sipariş, yanlış kod.
        QrPickupInput(PickupQr.encode('order-biz1-1', '999999')),
      ]) {
        await expectLater(
          orders.verifyPickup('biz-1', input),
          throwsA(isA<PickupCodeNotFoundException>()),
        );
      }
      expect(
        pickupErrorMessage(const PickupCodeNotFoundException()),
        'Bu kodla bir sipariş bulunamadı.',
      );
    });

    test('başka işletmenin siparişi', () async {
      await expectLater(
        orders.verifyPickup('biz-2', const CodePickupInput('418207')),
        throwsA(isA<PickupWrongBusinessException>()),
      );
      expect(
        pickupErrorMessage(const PickupWrongBusinessException()),
        'Bu sipariş başka bir işletmeye ait.',
      );
      // Durum değişmedi.
      expect(
        orders
            .ordersOfBusiness('biz-1')
            .firstWhere((o) => o.customerName == 'Mert Aksoy')
            .status,
        OrderStatus.odendi,
      );
    });

    test('bugüne ait olmayan sipariş', () async {
      // 7 gün önceki Moda Fırını siparişi.
      final old = (await orders.getOrderById('order-past-3'))!;
      await expectLater(
        orders.verifyPickup('biz-1', QrPickupInput(old.qrPayload)),
        throwsA(isA<PickupNotTodayException>()),
      );
      expect(
        pickupErrorMessage(const PickupNotTodayException()),
        'Bu sipariş bugün için değil.',
      );
    });

    test('iptal edilmiş sipariş', () async {
      now = at(15);
      final mine = await orders.createOrder('bag-1', 1);
      await orders.cancelOrder(mine.id);
      now = at(19, 30);
      await expectLater(
        orders.verifyPickup('biz-1', QrPickupInput(mine.qrPayload)),
        throwsA(isA<PickupCancelledException>()),
      );
      expect(
        pickupErrorMessage(const PickupCancelledException()),
        'Bu sipariş iptal edilmiş.',
      );
    });

    test('teslim saati başlamadıysa uyarı; onaylanınca teslim', () async {
      now = at(15);
      final error = await orders
          .verifyPickup('biz-1', const CodePickupInput('418207'))
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(error, isA<PickupTooEarlyException>());
      expect(
        pickupErrorMessage(error!),
        'Teslim saati henüz başlamadı. Yine de teslim edilsin mi?',
      );
      expect(
        orders
            .ordersOfBusiness('biz-1')
            .firstWhere((o) => o.pickupCode == '418207')
            .status,
        OrderStatus.odendi,
      );

      final order = await orders.verifyPickup(
        'biz-1',
        const CodePickupInput('418207'),
        allowEarly: true,
      );
      expect(order.status, OrderStatus.teslimEdildi);
      expect(order.pickedUpAt, at(15));
    });

    test('süresi geçen sipariş teslim edilemez', () async {
      now = at(20, 1);
      final error = await orders
          .verifyPickup('biz-1', const CodePickupInput('418207'))
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(error, isA<PickupExpiredException>());
      expect(pickupErrorMessage(error!), contains("20:00'de"));
    });
  });

  group('gelmedi', () {
    test('teslim bitişi geçen ödenmiş sipariş okumada gelmedi olur', () async {
      now = at(15);
      final mine = await orders.createOrder('bag-1', 1);
      expect((await orders.getActiveOrders()).map((o) => o.id), [mine.id]);

      now = at(19, 59);
      expect(await orders.getActiveOrders(), hasLength(1));

      now = at(20);
      expect(await orders.getActiveOrders(), isEmpty);
      final past = await orders.getPastOrders();
      expect(
        past.firstWhere((o) => o.id == mine.id).status,
        OrderStatus.gelmedi,
      );
      expect((await orders.getOrderById(mine.id))!.status, OrderStatus.gelmedi);

      // İşletme tarafı da aynı şekilde görür; teslim edilenler etkilenmez.
      final business = {
        for (final o in orders.ordersOfBusiness('biz-1')) o.pickupCode: o,
      };
      expect(business['418207']!.status, OrderStatus.gelmedi);
      expect(business['552318']!.status, OrderStatus.teslimEdildi);
    });

    test('gelmedi sipariş iptal edilemez', () async {
      now = at(15);
      final mine = await orders.createOrder('bag-1', 1);
      now = at(21);
      await expectLater(orders.cancelOrder(mine.id), throwsA(anything));
    });
  });
  group('deneme sınırı ve kilit (sunucuyla aynı kural)', () {
    Future<Object?> attempt(PickupInput input, [String biz = 'biz-1']) async {
      try {
        await orders.verifyPickup(biz, input);
        return null;
      } on Object catch (e) {
        return e;
      }
    }

    String wrongQr() => PickupQr.encode(
      orders
          .ordersOfBusiness('biz-1')
          .firstWhere((o) => o.pickupCode == '418207')
          .id,
      '999999',
    );

    test(
      'yanlış kodda kalan hak azalır; 5. yanlış siparişi kilitler',
      () async {
        for (final left in [4, 3, 2, 1]) {
          final error = await attempt(QrPickupInput(wrongQr()));
          expect(
            error,
            isA<PickupCodeNotFoundException>().having(
              (e) => e.remainingAttempts,
              'remainingAttempts',
              left,
            ),
          );
        }
        expect(
          pickupErrorMessage((await attempt(QrPickupInput(wrongQr())))!),
          "Çok fazla yanlış deneme. 19:45'ten sonra tekrar dene.",
        );
        // Kilitliyken doğru kod da reddedilir ve sipariş teslim edilmez.
        final locked = await attempt(QrPickupInput(mertQr()));
        expect(
          locked,
          isA<PickupLockedException>().having(
            (e) => e.until,
            'until',
            at(19, 45),
          ),
        );
        // 15 dk sonra kilit açılır.
        now = at(19, 46);
        expect(await attempt(QrPickupInput(mertQr())), isNull);
      },
    );

    test('kilit yalnızca o siparişi bağlar', () async {
      for (var i = 0; i < 5; i++) {
        await attempt(QrPickupInput(wrongQr()));
      }
      // Başka sipariş (Selin, zaten teslim) kilitli değil: kod doğrulanır.
      expect(
        await attempt(const CodePickupInput('552318')),
        isA<AlreadyPickedUpException>(),
      );
    });

    test('bulunamayan elle kodlar işletme başına 10 hakkı tüketir', () async {
      for (var i = 1; i <= 9; i++) {
        final error = await attempt(const CodePickupInput('000001'));
        expect(
          (error! as PickupCodeNotFoundException).remainingAttempts,
          10 - i,
        );
      }
      expect(
        await attempt(const CodePickupInput('000001')),
        isA<PickupLockedException>(),
      );
      // Elle kod kilitli; doğru kod da reddedilir. QR ile kendi siparişi
      // etkilenmez.
      expect(
        await attempt(const CodePickupInput('418207')),
        isA<PickupLockedException>(),
      );
      expect(await attempt(QrPickupInput(mertQr())), isNull);
    });

    test('biçimi bozuk girdi deneme sayılmaz', () async {
      for (var i = 0; i < 12; i++) {
        final error = await attempt(const CodePickupInput('12a456'));
        expect(
          (error! as PickupCodeNotFoundException).remainingAttempts,
          isNull,
        );
      }
      expect(await attempt(const CodePickupInput('418207')), isNull);
    });
  });
}
