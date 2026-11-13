import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/business/domain/bag_write_exception.dart';
import 'package:gida_app/features/business/domain/business_earnings.dart';
import 'package:gida_app/features/business/presentation/pickup_error_message.dart';
import 'package:gida_app/features/business/presentation/providers/business_panel_providers.dart';
import 'package:gida_app/features/business/presentation/providers/pickup_actions.dart';
import 'package:gida_app/features/orders/data/pickup_result_mapper.dart';
import 'package:gida_app/features/orders/data/supabase_order_repository.dart';
import 'package:gida_app/features/orders/domain/order.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:gida_app/features/orders/domain/pickup_exception.dart';
import 'package:gida_app/features/orders/domain/pickup_qr.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _biz = '00000000-0000-4000-8000-000000000001';
const _order = '00000000-0000-4000-8000-0000000000a1';
const _bag = '00000000-0000-4000-8000-000000000101';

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
      return http.Response.bytes(
        r.bodyBytes,
        r.statusCode,
        request: request,
        headers: r.headers,
      );
    }),
  );

  Map<String, dynamic> bodyOf(int i) =>
      jsonDecode(requests[i].body) as Map<String, dynamic>;
}

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _error(String code) => _json({
  'code': code,
  'message': 'hata',
  'details': null,
  'hint': null,
}, 400);

/// `pickup_result` satırı. Teslim saatleri UTC: Türkiye saati 19:00–20:00.
Map<String, dynamic> _result(String sonuc, {Map<String, dynamic>? extra}) => {
  'sonuc': sonuc,
  'kalan_deneme': null,
  'kilit_bitis': null,
  'order_id': _order,
  'bag_id': _bag,
  'baslik': 'Fırın paketi',
  'musteri_ad': 'Mert A.',
  'adet': 2,
  'tutar': '120.00',
  'teslim_baslangic': '2026-11-13T16:00:00+00:00',
  'teslim_bitis': '2026-11-13T17:00:00+00:00',
  'durum': 'odendi',
  'odeme_yontemi': 'online',
  'odeme_durumu': 'alindi',
  'teslim_zamani': null,
  ...?extra,
};

/// Siparişe bağlanamayan sonuç: sipariş alanları null.
Map<String, dynamic> _noOrder(String sonuc, {int? left, String? until}) => {
  'sonuc': sonuc,
  'kalan_deneme': left,
  'kilit_bitis': until,
  for (final key in [
    'order_id',
    'bag_id',
    'baslik',
    'musteri_ad',
    'adet',
    'tutar',
    'teslim_baslangic',
    'teslim_bitis',
    'durum',
    'odeme_yontemi',
    'odeme_durumu',
    'teslim_zamani',
  ])
    key: null,
};

final _qr = PickupQr.encode(_order, '418207');

void main() {
  group('verify_pickup parametreleri', () {
    test('QR: sipariş id + kod', () async {
      final fake = _Http((_) => _json(_result('teslim_edildi')));
      final repo = SupabaseOrderRepository(fake.client);
      await repo.verifyPickup(_biz, QrPickupInput(_qr));
      expect(fake.requests.single.url.path, endsWith('/rpc/verify_pickup'));
      expect(fake.bodyOf(0), {
        'p_business_id': _biz,
        'p_kod': '418207',
        'p_order_id': _order,
        'p_erken_izin': false,
      });
    });

    test('elle giriş: yalnızca kod (p_order_id yok)', () async {
      final fake = _Http((_) => _json(_result('teslim_edildi')));
      final repo = SupabaseOrderRepository(fake.client);
      await repo.verifyPickup(_biz, const CodePickupInput(' 418207 '));
      expect(fake.bodyOf(0), {
        'p_business_id': _biz,
        'p_kod': '418207',
        'p_erken_izin': false,
      });
    });

    test('allowEarly → p_erken_izin true', () async {
      final fake = _Http((_) => _json(_result('teslim_edildi')));
      final repo = SupabaseOrderRepository(fake.client);
      await repo.verifyPickup(_biz, QrPickupInput(_qr), allowEarly: true);
      expect(fake.bodyOf(0)['p_erken_izin'], isTrue);
    });

    test('biçimi bozuk QR ve kod ağa çıkmaz', () async {
      final fake = _Http((_) => _json(_result('teslim_edildi')));
      final repo = SupabaseOrderRepository(fake.client);
      for (final input in const [
        QrPickupInput('rastgele'),
        QrPickupInput('gidaapp:order:x:12345'),
        CodePickupInput('12345'),
        CodePickupInput('12a456'),
        CodePickupInput(''),
      ]) {
        await expectLater(
          repo.verifyPickup(_biz, input),
          throwsA(
            isA<PickupCodeNotFoundException>().having(
              (e) => e.remainingAttempts,
              'remainingAttempts',
              isNull,
            ),
          ),
        );
      }
      expect(fake.requests, isEmpty);
    });

    test('QR içindeki id uuid değilse (22P02) kod bulunamadı', () async {
      final fake = _Http((_) => _error('22P02'));
      final repo = SupabaseOrderRepository(fake.client);
      await expectLater(
        repo.verifyPickup(
          _biz,
          QrPickupInput(PickupQr.encode('order-7', '418207')),
        ),
        throwsA(isA<PickupCodeNotFoundException>()),
      );
    });

    test('GB002 → NotBusinessMemberException; GB001 olduğu gibi', () async {
      var code = 'GB002';
      final fake = _Http((_) => _error(code));
      final repo = SupabaseOrderRepository(fake.client);
      final member = await repo
          .verifyPickup(_biz, QrPickupInput(_qr))
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(member, isA<NotBusinessMemberException>());
      expect(pickupErrorMessage(member!), 'Bu işletmede yetkin yok.');

      code = 'GB001';
      await expectLater(
        repo.verifyPickup(_biz, QrPickupInput(_qr)),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('sonuc → istisna / sipariş', () {
    Future<Object?> run(Map<String, dynamic> row) async {
      final repo = SupabaseOrderRepository(_Http((_) => _json(row)).client);
      try {
        return await repo.verifyPickup(_biz, QrPickupInput(_qr));
      } on Object catch (e) {
        return e;
      }
    }

    test('teslim_edildi: sipariş döner (Türkiye saati, birim fiyat)', () async {
      final result = await run(
        _result(
          'teslim_edildi',
          extra: {
            'durum': 'teslim_edildi',
            'teslim_zamani': '2026-11-13T16:30:00+00:00',
          },
        ),
      );
      final order = result! as Order;
      expect(order.id, _order);
      expect(order.bagId, _bag);
      expect(order.businessId, _biz);
      expect(order.customerName, 'Mert A.');
      expect(order.quantity, 2);
      expect(order.totalPrice, 120);
      expect(order.unitPrice, 60);
      expect(order.status, OrderStatus.teslimEdildi);
      expect(order.pickupStart, DateTime(2026, 11, 13, 19));
      expect(order.pickedUpAt, DateTime(2026, 11, 13, 19, 30));
      expect(order.pickupCode, isEmpty); // kod asla dönmez
    });

    test('kod_bulunamadi: kalan hak', () async {
      final error = await run(_noOrder('kod_bulunamadi', left: 3));
      expect(
        error,
        isA<PickupCodeNotFoundException>().having(
          (e) => e.remainingAttempts,
          'remainingAttempts',
          3,
        ),
      );
      expect(pickupErrorMessage(error!), 'Kod hatalı. 3 deneme hakkın kaldı.');
    });

    test('kod_bulunamadi: kalan hak yoksa genel mesaj', () async {
      final error = await run(_noOrder('kod_bulunamadi'));
      expect(pickupErrorMessage(error!), 'Bu kodla bir sipariş bulunamadı.');
    });

    test('son hakkı tüketen yanlış deneme kilit olur', () async {
      final error = await run(
        _noOrder('kod_bulunamadi', left: 0, until: '2026-11-13T16:45:00+00:00'),
      );
      expect(
        error,
        isA<PickupLockedException>().having(
          (e) => e.until,
          'until',
          DateTime(2026, 11, 13, 19, 45),
        ),
      );
    });

    test('kilitli: kilit_bitis Türkiye saatinde mesajda', () async {
      final error = await run(
        _noOrder('kilitli', left: 0, until: '2026-11-13T16:45:00+00:00'),
      );
      expect(error, isA<PickupLockedException>());
      expect(
        pickupErrorMessage(error!),
        "Çok fazla yanlış deneme. 19:45'ten sonra tekrar dene.",
      );
    });

    test('kilit_bitis saat dilimsiz gelirse de UTC sayılır', () async {
      final error = await run(
        _noOrder('kilitli', left: 0, until: '2026-11-13T21:05:00'),
      );
      expect(
        (error! as PickupLockedException).until,
        DateTime(2026, 11, 14, 0, 5),
      );
    });

    test('tek tek sonuçlar', () async {
      expect(
        await run(_result('baska_isletme')),
        isA<PickupWrongBusinessException>(),
      );
      expect(await run(_result('bugun_degil')), isA<PickupNotTodayException>());
      expect(await run(_result('iptal')), isA<PickupCancelledException>());
      expect(
        await run(_result('suresi_gecti')),
        isA<PickupExpiredException>().having(
          (e) => e.pickupEnd,
          'pickupEnd',
          DateTime(2026, 11, 13, 20),
        ),
      );

      final already = await run(
        _result(
          'zaten_teslim',
          extra: {
            'durum': 'teslim_edildi',
            'teslim_zamani': '2026-11-13T16:30:00+00:00',
          },
        ),
      );
      expect(
        already,
        isA<AlreadyPickedUpException>().having(
          (e) => e.pickedUpAt,
          'pickedUpAt',
          DateTime(2026, 11, 13, 19, 30),
        ),
      );
      expect(
        pickupErrorMessage(already!),
        "Bu sipariş saat 19:30'da teslim edildi.",
      );
    });

    test('erken: uyarı siparişle birlikte gelir', () async {
      final error = await run(_result('erken'));
      expect(
        error,
        isA<PickupTooEarlyException>().having(
          (e) => e.order.id,
          'order.id',
          _order,
        ),
      );
      expect(pickupErrorMessage(error!), earlyPickupMessage);
    });

    test('bilinmeyen ya da eksik sonuc FormatException', () async {
      expect(await run(_result('yeni_bir_sonuc')), isA<FormatException>());
      expect(
        () => orderFromPickupResult({'sonuc': null}, businessId: _biz),
        throwsFormatException,
      );
    });
  });

  test('saat ekleri: ayrılma hâli', () {
    DateTime t(int h, int m) => DateTime(2026, 11, 13, h, m);
    expect(Formatters.timeWithAblative(t(19, 45)), "19:45'ten");
    expect(Formatters.timeWithAblative(t(19, 0)), "19:00'dan");
    expect(Formatters.timeWithAblative(t(20, 30)), "20:30'dan");
    expect(Formatters.timeWithAblative(t(18, 40)), "18:40'tan");
    expect(Formatters.timeWithAblative(t(0, 0)), "00:00'dan");
    expect(Formatters.timeWithAblative(t(12, 20)), "12:20'den");
  });

  group('PickupActions (erken onayı ve yenileme)', () {
    late _Http fake;
    late List<String> results;
    late Map<String, int> loads;
    late ProviderContainer container;

    setUp(() {
      results = [];
      loads = {};
      fake = _Http((request) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final sonuc = body['p_erken_izin'] == true
            ? 'teslim_edildi'
            : results.removeAt(0);
        return _json(
          _result(
            sonuc,
            extra: sonuc == 'teslim_edildi'
                ? {
                    'durum': 'teslim_edildi',
                    'teslim_zamani': '2026-11-13T15:30:00+00:00',
                  }
                : null,
          ),
        );
      });
      T count<T>(String name, T value) {
        loads[name] = (loads[name] ?? 0) + 1;
        return value;
      }

      container = ProviderContainer(
        overrides: [
          orderRepositoryProvider.overrideWithValue(
            SupabaseOrderRepository(fake.client),
          ),
          activeBusinessIdProvider.overrideWithValue(_biz),
          todayBusinessOrdersProvider.overrideWith(
            (ref) async => count('orders', <Order>[]),
          ),
          monthlyEarningsProvider.overrideWith(
            (ref) async => count<BusinessEarnings?>('earnings', null),
          ),
          todayBagProvider.overrideWith(
            (ref) async => count<Bag?>('bag', null),
          ),
          activeOrdersProvider.overrideWith(
            (ref) async => count('active', <Order>[]),
          ),
          pastOrdersProvider.overrideWith(
            (ref) async => count('past', <Order>[]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container
        ..listen(todayBusinessOrdersProvider, (_, _) {})
        ..listen(monthlyEarningsProvider, (_, _) {})
        ..listen(todayBagProvider, (_, _) {})
        ..listen(activeOrdersProvider, (_, _) {})
        ..listen(pastOrdersProvider, (_, _) {});
    });

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test(
      'erken → onay → p_erken_izin true ile tekrar; sonra yenilenir',
      () async {
        await settle();
        expect(loads.values, everyElement(1));
        results.add('erken');
        final actions = container.read(pickupActionsProvider);

        await expectLater(
          actions.verify(QrPickupInput(_qr)),
          throwsA(isA<PickupTooEarlyException>()),
        );
        await settle();
        // Uyarı: panel yenilenmez.
        expect(loads.values, everyElement(1));

        final order = await actions.verify(
          QrPickupInput(_qr),
          allowEarly: true,
        );
        expect(order.status, OrderStatus.teslimEdildi);
        expect(fake.requests, hasLength(2));
        expect(fake.bodyOf(0)['p_erken_izin'], isFalse);
        expect(fake.bodyOf(1)['p_erken_izin'], isTrue);
        expect(fake.bodyOf(1)['p_order_id'], _order);
        expect(fake.bodyOf(1)['p_kod'], '418207');

        await settle();
        expect(loads, {
          'orders': 2,
          'earnings': 2,
          'bag': 2,
          'active': 2,
          'past': 2,
        });
      },
    );

    test('reddedilen doğrulama hiçbir şeyi yenilemez', () async {
      results.add('iptal');
      await expectLater(
        container.read(pickupActionsProvider).verify(QrPickupInput(_qr)),
        throwsA(isA<PickupCancelledException>()),
      );
      await settle();
      expect(loads.values, everyElement(1));
    });
  });
}
