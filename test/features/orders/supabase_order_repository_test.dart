import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/supabase/supabase_not_connected_exception.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/data/supabase_business_order_repository.dart';
import 'package:gida_app/features/orders/data/order_repository.dart';
import 'package:gida_app/features/orders/data/order_row_mapper.dart';
import 'package:gida_app/features/orders/data/payment_service.dart';
import 'package:gida_app/features/orders/data/supabase_order_repository.dart';
import 'package:gida_app/features/orders/domain/order.dart';
import 'package:gida_app/features/orders/domain/order_exception.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:gida_app/features/orders/domain/payment.dart';
import 'package:gida_app/features/orders/domain/pickup_qr.dart';
import 'package:gida_app/features/orders/presentation/order_error_message.dart';
import 'package:gida_app/features/orders/presentation/providers/order_actions.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _orderId = '00000000-0000-4000-8000-0000000000a1';
const _bagId = '00000000-0000-4000-8000-000000000101';
const _bizId = '00000000-0000-4000-8000-000000000001';
const _user = 'user-uuid';

/// Atılan istekleri kaydeden sahte HTTP; ağ yok.
class _Http {
  _Http(this.handler);

  final http.Response Function(http.Request request) handler;
  final requests = <http.Request>[];

  SupabaseClient get client => SupabaseClient(
    'http://localhost',
    'anon',
    httpClient: MockClient((request) async {
      requests.add(request);
      final r = handler(request);
      // postgrest `response.request`'i okur.
      return http.Response.bytes(
        r.bodyBytes,
        r.statusCode,
        request: request,
        headers: r.headers,
      );
    }),
  );

  Map<String, dynamic> bodyOf(int index) =>
      jsonDecode(requests[index].body) as Map<String, dynamic>;
}

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _empty([int status = 204]) => http.Response('', status);

http.Response _error(String code, {String? detail}) => _json({
  'code': code,
  'message': 'hata',
  'details': detail,
  'hint': null,
}, 400);

Map<String, dynamic> _row({
  String durum = 'odendi',
  String gorunen = 'odendi',
  String? kod = '418207',
  int? puan,
  String? teslimZamani,
}) => {
  'id': _orderId,
  'bag_id': _bagId,
  'business_id': _bizId,
  'baslik': 'Fırın paketi',
  'isletme_ad': 'Moda Fırını',
  'isletme_adres': 'Moda Caddesi, Kadıköy',
  'kategori': 'firin',
  'lat': 40.985,
  'lng': 29.027,
  // UTC → Türkiye saati 19:00 / 20:00
  'teslim_baslangic': '2026-11-12T16:00:00+00:00',
  'teslim_bitis': '2026-11-12T17:00:00+00:00',
  'tarih': '2026-11-12',
  'adet': 2,
  'tutar': '120.00',
  'birim_fiyat': 60,
  'normal_tutar': 360.0,
  'durum': durum,
  'gorunen_durum': gorunen,
  'odeme_yontemi': 'online',
  'odeme_durumu': 'alindi',
  'teslim_kodu': kod,
  'puan': puan,
  'olusturma_zamani': '2026-11-12T12:30:00+00:00',
  'teslim_zamani': teslimZamani,
};

SupabaseOrderRepository _repo(_Http http) =>
    SupabaseOrderRepository(http.client, currentUserId: () => _user);

final _bag = Bag(
  id: _bagId,
  businessId: _bizId,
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
  final paid = <double>[];
  final refunded = <String>[];

  @override
  PaymentMethod get savedMethod => const PaymentMethod(last4: '4242');

  @override
  Future<PaymentResult> pay(double amount) async {
    paid.add(amount);
    return const PaymentResult(paymentId: 'pay-1');
  }

  @override
  Future<void> refund(String paymentId) async => refunded.add(paymentId);
}

class _FailingOrders implements OrderRepository {
  _FailingOrders(this.error);

  final Object error;
  String? paymentIdSeen;

  @override
  Future<Order> createOrder(
    String bagId,
    int quantity, {
    String? paymentId,
  }) async {
    paymentIdSeen = paymentId;
    throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Object> _errorOf(Future<Object?> call) =>
    call.then<Object>((_) => 'başarılı', onError: (Object e) => e);

void main() {
  group('orderFromRow', () {
    test('alanlar eşlenir; saatler Türkiye saatidir', () {
      final order = orderFromRow(_row(), customerId: _user);
      expect(order.id, _orderId);
      expect(order.bagId, _bagId);
      expect(order.businessId, _bizId);
      expect(order.businessName, 'Moda Fırını');
      expect(order.category, BagCategory.firin);
      expect(order.quantity, 2);
      expect(order.totalPrice, 120);
      expect(order.unitPrice, 60);
      expect(order.originalTotal, 360);
      expect(order.pickupStart, DateTime(2026, 11, 12, 19));
      expect(order.pickupEnd, DateTime(2026, 11, 12, 20));
      expect(order.createdAt, DateTime(2026, 11, 12, 15, 30));
      expect(order.customerId, _user);
      expect(order.status, OrderStatus.odendi);
      expect(order.isActive, isTrue);
      expect(order.rating, isNull);
      expect(order.pickedUpAt, isNull);
    });

    test('teslim kodu QR içeriğine girer', () {
      final order = orderFromRow(_row(), customerId: _user);
      expect(order.pickupCode, '418207');
      expect(order.qrPayload, PickupQr.encode(_orderId, '418207'));
    });

    test('durum yerine gorunen_durum kullanılır (bitiş geçmiş → gelmedi)', () {
      final order = orderFromRow(_row(gorunen: 'gelmedi'), customerId: _user);
      expect(order.status, OrderStatus.gelmedi);
      expect(order.isActive, isFalse);
    });

    test('puan ve teslim zamanı eşlenir', () {
      final order = orderFromRow(
        _row(
          durum: 'teslim_edildi',
          gorunen: 'teslim_edildi',
          puan: 4,
          teslimZamani: '2026-11-12T16:20:00Z',
        ),
        customerId: _user,
      );
      expect(order.status, OrderStatus.teslimEdildi);
      expect(order.rating, 4);
      expect(order.canBeRated, isFalse);
      expect(order.pickedUpAt, DateTime(2026, 11, 12, 19, 20));
    });

    test('puansız teslim edilmiş sipariş puanlanabilir', () {
      final order = orderFromRow(
        _row(durum: 'teslim_edildi', gorunen: 'teslim_edildi'),
        customerId: _user,
      );
      expect(order.canBeRated, isTrue);
    });

    test('kod yoksa boş metin (çökmez)', () {
      expect(orderFromRow(_row(kod: null), customerId: _user).pickupCode, '');
    });
  });

  group('orderExceptionFromPostgrest', () {
    PostgrestException pg(String code, [Object? details]) =>
        PostgrestException(message: 'x', code: code, details: details);

    test('GA002 ve GA003 → BagNotFoundException', () {
      expect(
        orderExceptionFromPostgrest(pg('GA002')),
        isA<BagNotFoundException>(),
      );
      expect(
        orderExceptionFromPostgrest(pg('GA003')),
        isA<BagNotFoundException>(),
      );
    });

    test('GA004 → ReservationClosedException', () {
      expect(
        orderExceptionFromPostgrest(pg('GA004')),
        isA<ReservationClosedException>(),
      );
    });

    test('GA005 → SoldOutException(kalan_adet)', () {
      final e = orderExceptionFromPostgrest(pg('GA005', '{"kalan_adet": 1}'));
      expect(e, isA<SoldOutException>());
      expect((e! as SoldOutException).remaining, 1);
    });

    test('GA006 → LimitExceededException(onceki_adet)', () {
      final e = orderExceptionFromPostgrest(pg('GA006', '{"onceki_adet": 1}'));
      expect(e, isA<LimitExceededException>());
      expect((e! as LimitExceededException).alreadyOrdered, 1);
    });

    test('ayrıntı eksik, bozuk ya da harita ise güvenle okunur', () {
      expect(
        (orderExceptionFromPostgrest(pg('GA005'))! as SoldOutException)
            .remaining,
        0,
      );
      expect(
        (orderExceptionFromPostgrest(pg('GA005', '{bozuk'))!
                as SoldOutException)
            .remaining,
        0,
      );
      expect(
        (orderExceptionFromPostgrest(pg('GA006', {'onceki_adet': 2}))!
                as LimitExceededException)
            .alreadyOrdered,
        2,
      );
    });

    test('GA008, GA009, GA010', () {
      expect(
        orderExceptionFromPostgrest(pg('GA008')),
        isA<OrderNotFoundException>(),
      );
      expect(
        orderExceptionFromPostgrest(pg('GA009')),
        isA<OrderNotActiveException>(),
      );
      expect(
        orderExceptionFromPostgrest(pg('GA010')),
        isA<CancellationClosedException>(),
      );
    });

    test('GA001, GA007, 22023, 42501 ve bilinmeyen kod eşlenmez', () {
      for (final code in ['GA001', 'GA007', '22023', '42501', 'XX000']) {
        expect(orderExceptionFromPostgrest(pg(code)), isNull, reason: code);
      }
    });
  });

  group('hata kodu → istemci hatası → kullanıcı mesajı (HTTP üzerinden)', () {
    const closed =
        'Bu paketin rezervasyon süresi doldu. Teslim bitişinden 30 dakika '
        'öncesine kadar rezervasyon yapılabilir.';
    const notOnSale = 'Bu paket artık satışta değil.';

    final createCases = <(String, String?, Type, String)>[
      ('GA002', null, BagNotFoundException, notOnSale),
      ('GA003', null, BagNotFoundException, notOnSale),
      ('GA004', null, ReservationClosedException, closed),
      (
        'GA005',
        '{"kalan_adet": 0}',
        SoldOutException,
        'Üzgünüz, son paket az önce satıldı.',
      ),
      (
        'GA005',
        '{"kalan_adet": 1}',
        SoldOutException,
        'Üzgünüz, yalnızca 1 paket kaldı. Adedi azaltıp tekrar dene.',
      ),
      (
        'GA006',
        '{"onceki_adet": 2}',
        LimitExceededException,
        'Bu işletmeden bugün 2 paket aldın; günlük sınıra ulaştın.',
      ),
      (
        'GA006',
        '{"onceki_adet": 1}',
        LimitExceededException,
        'Bu işletmeden bugün 1 paket aldın; en fazla 1 paket daha alabilirsin.',
      ),
    ];
    for (final (code, detail, type, message) in createCases) {
      test('create_order $code ${detail ?? ''}', () async {
        final http = _Http((_) => _error(code, detail: detail));
        final error = await _errorOf(
          _repo(http).createOrder(_bagId, 1, paymentId: 'p'),
        );
        expect(error.runtimeType, type);
        expect(orderErrorMessage(error), message);
      });
    }

    final cancelCases = <(String, Type, String)>[
      ('GA008', OrderNotFoundException, 'Sipariş bulunamadı.'),
      ('GA009', OrderNotActiveException, 'Bu sipariş artık iptal edilemiyor.'),
      (
        'GA010',
        CancellationClosedException,
        'Ücretsiz iptal süresi doldu; sipariş iptal edilemiyor.',
      ),
    ];
    for (final (code, type, message) in cancelCases) {
      test('cancel_order $code', () async {
        final http = _Http((_) => _error(code));
        final error = await _errorOf(_repo(http).cancelOrder(_orderId));
        expect(error.runtimeType, type);
        expect(orderErrorMessage(error), message);
      });
    }

    test('eşlenmeyen kod (GA007) Postgrest hatası olarak yükselir', () async {
      final http = _Http((_) => _error('GA007'));
      await expectLater(
        _repo(http).createOrder(_bagId, 1, paymentId: 'p'),
        throwsA(isA<PostgrestException>()),
      );
      expect(
        orderErrorMessage(const PostgrestException(message: 'x')),
        'Bir şeyler ters gitti. Lütfen tekrar dene.',
      );
    });

    test('uuid olmayan paket id → BagNotFoundException', () async {
      final http = _Http((_) => _error('22P02'));
      await expectLater(
        _repo(http).createOrder('bag-1', 1, paymentId: 'p'),
        throwsA(isA<BagNotFoundException>()),
      );
    });

    test('uuid olmayan sipariş id iptalde → OrderNotFoundException', () async {
      final http = _Http((_) => _error('22P02'));
      await expectLater(
        _repo(http).cancelOrder('order-1'),
        throwsA(isA<OrderNotFoundException>()),
      );
    });
  });

  group('SupabaseOrderRepository RPC çağrıları', () {
    test('createOrder: parametreler; siparişi my_orders ile okur', () async {
      final http = _Http((request) {
        if (request.url.path.endsWith('/rpc/create_order')) {
          return _json(_orderId);
        }
        return _json([_row()]);
      });
      final order = await _repo(http)
          .createOrder(_bagId, 2, paymentId: 'pay-9');

      expect(http.requests, hasLength(2));
      expect(http.requests[0].url.path, endsWith('/rpc/create_order'));
      expect(http.bodyOf(0), {
        'p_bag_id': _bagId,
        'p_adet': 2,
        'p_odeme_yontemi': 'online',
        'p_odeme_id': 'pay-9',
      });
      expect(http.requests[1].url.path, endsWith('/rpc/my_orders'));
      expect(http.bodyOf(1), {'p_order_id': _orderId});
      expect(order.id, _orderId);
      expect(order.customerId, _user);
    });

    test('getActiveOrders / getPastOrders p_aktif gönderir', () async {
      final http = _Http((_) => _json([_row()]));
      final repo = _repo(http);
      expect(await repo.getActiveOrders(), hasLength(1));
      expect(await repo.getPastOrders(), hasLength(1));
      expect(http.bodyOf(0), {'p_aktif': true});
      expect(http.bodyOf(1), {'p_aktif': false});
    });

    test('getOrderById: yoksa null, uuid değilse null', () async {
      expect(
        await _repo(_Http((_) => _json([]))).getOrderById(_orderId),
        isNull,
      );
      expect(
        await _repo(_Http((_) => _error('22P02'))).getOrderById('order-1'),
        isNull,
      );
    });

    test('cancelOrder: cancel_order çağrılır, güncel sipariş döner', () async {
      final http = _Http((request) {
        if (request.url.path.endsWith('/rpc/cancel_order')) return _empty();
        return _json([_row(durum: 'iptal_musteri', gorunen: 'iptal_musteri')]);
      });
      final order = await _repo(http).cancelOrder(_orderId);
      expect(http.requests[0].url.path, endsWith('/rpc/cancel_order'));
      expect(http.bodyOf(0), {'p_order_id': _orderId});
      expect(order.status, OrderStatus.iptalMusteri);
    });

    test('rateOrder: reviews insert (order_id, puan)', () async {
      final http = _Http((request) {
        if (request.url.path.endsWith('/reviews')) return _empty(201);
        return _json([
          _row(durum: 'teslim_edildi', gorunen: 'teslim_edildi', puan: 5),
        ]);
      });
      final order = await _repo(http).rateOrder(_orderId, 5);
      expect(http.requests[0].method, 'POST');
      expect(http.requests[0].url.path, endsWith('/reviews'));
      expect(http.bodyOf(0), {'order_id': _orderId, 'puan': 5});
      expect(order.rating, 5);
    });

    test('rateOrder: 23505 → AlreadyRatedException', () async {
      final http = _Http((_) => _error('23505'));
      await expectLater(
        _repo(http).rateOrder(_orderId, 5),
        throwsA(isA<AlreadyRatedException>()),
      );
      expect(
        orderErrorMessage(const AlreadyRatedException()),
        'Bu siparişi zaten puanladın.',
      );
    });

    test('rateOrder: 42501 → OrderNotRateableException', () async {
      final http = _Http((_) => _error('42501'));
      await expectLater(
        _repo(http).rateOrder(_orderId, 5),
        throwsA(isA<OrderNotRateableException>()),
      );
      expect(
        orderErrorMessage(const OrderNotRateableException()),
        'Yalnızca teslim aldığın siparişleri puanlayabilirsin.',
      );
    });

    test('rateOrder: aralık dışı puan ağa çıkmadan ArgumentError', () async {
      final http = _Http((_) => _json([]));
      await expectLater(
        _repo(http).rateOrder(_orderId, 6),
        throwsArgumentError,
      );
      expect(http.requests, isEmpty);
    });

    test('verifyPickup açık "henüz bağlanmadı" hatası verir', () async {
      final http = _Http((_) => _json([]));
      await expectLater(
        _repo(http).verifyPickup(_bizId, const CodePickupInput('123456')),
        throwsA(isA<SupabaseNotConnectedException>()),
      );
      expect(http.requests, isEmpty);
    });

    test('işletme siparişleri Supabase modunda açık hata verir', () async {
      await expectLater(
        const SupabaseBusinessOrderRepository().getOrders(
          _bizId,
          from: DateTime(2026, 11, 12),
          to: DateTime(2026, 11, 13),
        ),
        throwsA(isA<SupabaseNotConnectedException>()),
      );
    });
  });

  group('OrderActions.checkout', () {
    Future<(_SpyPayment, _FailingOrders, Object?)> run(Object error) async {
      final payment = _SpyPayment();
      final orders = _FailingOrders(error);
      final container = ProviderContainer(
        overrides: [
          paymentServiceProvider.overrideWithValue(payment),
          orderRepositoryProvider.overrideWithValue(orders),
        ],
      );
      addTearDown(container.dispose);
      Object? thrown;
      try {
        await container
            .read(orderActionsProvider)
            .checkout(bag: _bag, quantity: 2);
      } on Object catch (e) {
        thrown = e;
      }
      return (payment, orders, thrown);
    }

    test('sipariş hatasında (ör. tükendi) ödeme iade edilir', () async {
      final (payment, orders, thrown) = await run(
        const SoldOutException(remaining: 0),
      );
      expect(thrown, isA<SoldOutException>());
      expect(payment.paid, [120]);
      expect(orders.paymentIdSeen, 'pay-1');
      expect(payment.refunded, ['pay-1']);
    });

    test('sunucu/ağ hatasında da iade edilir ve hata yükselir', () async {
      final (payment, _, thrown) = await run(
        const PostgrestException(message: 'x', code: 'GA007'),
      );
      expect(thrown, isA<PostgrestException>());
      expect(payment.refunded, ['pay-1']);
    });
  });
}
