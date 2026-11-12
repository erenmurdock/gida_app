import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/turkey_time.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/data/business_bag_repository.dart';
import 'package:gida_app/features/business/data/business_error_mapper.dart';
import 'package:gida_app/features/business/data/business_order_row_mapper.dart';
import 'package:gida_app/features/business/data/business_row_mapper.dart';
import 'package:gida_app/features/business/data/supabase_business_bag_repository.dart';
import 'package:gida_app/features/business/data/supabase_business_order_repository.dart';
import 'package:gida_app/features/business/data/supabase_business_repository.dart';
import 'package:gida_app/features/business/domain/bag_draft.dart';
import 'package:gida_app/features/business/domain/bag_write_exception.dart';
import 'package:gida_app/features/business/domain/business.dart';
import 'package:gida_app/features/business/domain/business_earnings.dart';
import 'package:gida_app/features/business/domain/business_member.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _biz = '00000000-0000-4000-8000-000000000001';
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

Map<String, dynamic> _bizRow({
  String rol = 'sahip',
  String durum = 'onaylandi',
}) {
  final owner = rol == 'sahip';
  return {
    'id': _biz,
    'ad': 'Moda Fırını',
    'adres': 'Moda Caddesi',
    'kategori': 'firin',
    'lat': 40.98,
    'lng': 29.02,
    'durum': durum,
    'rol': rol,
    'puan': '4.70',
    'degerlendirme_sayisi': 12,
    'olusturma_zamani': '2026-11-01T09:00:00+00:00',
    'commission_rate': owner ? '0.1500' : null,
    'free_until': owner ? '2026-12-01T09:00:00+00:00' : null,
    'onay_zamani': owner ? '2026-11-01T09:00:00+00:00' : null,
    'yetkili_ad': owner ? 'Deniz Kaya' : null,
    'vergi_no': owner ? '1234567890' : null,
    'iban': owner ? 'TR330006100519786457841326' : null,
  };
}

Map<String, dynamic> _bagRow({int adet = 5, int kalan = 3}) => {
  'id': _bag,
  'business_id': _biz,
  'baslik': 'Sürpriz ekmek paketi',
  'aciklama': 'Günün ekmekleri',
  'normal_fiyat': '180.00',
  'satis_fiyati': '60.00',
  'adet': adet,
  'kalan_adet': kalan,
  'teslim_baslangic': '2026-11-12T16:00:00+00:00',
  'teslim_bitis': '2026-11-12T17:00:00+00:00',
  'tarih': '2026-11-12',
  'etiketler': ['vegan'],
  'olusturma_zamani': '2026-11-12T06:00:00+00:00',
  'isletme_ad': 'Moda Fırını',
  'isletme_adres': 'Moda Caddesi',
  'kategori': 'firin',
  'lat': 40.98,
  'lng': 29.02,
  'puan': '4.70',
  'degerlendirme_sayisi': 12,
};

void main() {
  final now = DateTime(2026, 11, 12, 15);

  group('addMonths', () {
    test('ay sonuna sıkıştırır, taşmaz', () {
      expect(
        addMonths(DateTime(2026, 1, 31, 10, 30), 1),
        DateTime(2026, 2, 28, 10, 30),
      );
      expect(addMonths(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
      expect(addMonths(DateTime(2026, 12, 15, 9), 1), DateTime(2027, 1, 15, 9));
      expect(addMonths(DateTime(2026, 3, 31), 1), DateTime(2026, 4, 30));
      expect(addMonths(DateTime(2026, 11, 12), 1), DateTime(2026, 12, 12));
    });
  });

  group('my_businesses eşleme', () {
    test('sahip: tüm alanlar', () {
      final my = myBusinessFromRow(_bizRow());
      expect(my.role, BusinessRole.sahip);
      expect(my.business.status, BusinessStatus.onaylandi);
      expect(my.business.commissionRate, 0.15);
      // UTC 09:00 → Türkiye 12:00
      expect(my.business.freeUntil, DateTime(2026, 12, 1, 12));
      expect(my.business.iban, startsWith('TR33'));
      expect(my.business.rating, 4.7);
    });

    test('çalışan: sahibe özel alanlar null, çökmez', () {
      final my = myBusinessFromRow(_bizRow(rol: 'calisan'));
      expect(my.role, BusinessRole.calisan);
      expect(my.business.commissionRate, 0);
      expect(my.business.freeUntil, isNull);
      expect(my.business.iban, isNull);
      expect(my.business.freeDaysLeft(now), 0);
    });
  });

  group('SupabaseBusinessRepository', () {
    test('getMyBusinesses → my_businesses, userId gönderilmez', () async {
      final http = _Http((_) => _json([_bizRow()]));
      final repo = SupabaseBusinessRepository(http.client);
      final list = await repo.getMyBusinesses('x');
      expect(list.single.business.name, 'Moda Fırını');
      expect(http.requests.single.url.path, endsWith('/rpc/my_businesses'));
      expect(http.bodyOf(0), isEmpty);
    });

    test('getBusiness / getMyBusiness: p_business_id, yoksa null', () async {
      final http = _Http((_) => _json([_bizRow(rol: 'calisan')]));
      final repo = SupabaseBusinessRepository(http.client);
      final my = await repo.getMyBusiness(_biz);
      expect(my!.role, BusinessRole.calisan);
      expect(http.bodyOf(0), {'p_business_id': _biz});

      final none = SupabaseBusinessRepository(_Http((_) => _json([])).client);
      expect(await none.getBusiness(_biz), isNull);
      final bad = SupabaseBusinessRepository(
        _Http((_) => _error('22P02')).client,
      );
      expect(await bad.getBusiness('biz-1'), isNull);
    });

    test('takipçi sayısı → business_follower_count', () async {
      final http = _Http((_) => _json(23));
      final repo = SupabaseBusinessRepository(http.client);
      expect(await repo.getNotifyFollowerCount(_biz), 23);
      expect(
        http.requests.single.url.path,
        endsWith('/rpc/business_follower_count'),
      );
      expect(http.bodyOf(0), {'p_business_id': _biz});
    });

    test('watch: bekleyen varken yoklar, onaylanınca yayar ve durur', () async {
      var calls = 0;
      final http = _Http((_) {
        calls++;
        return _json([_bizRow(durum: calls < 2 ? 'beklemede' : 'onaylandi')]);
      });
      final repo = SupabaseBusinessRepository(
        http.client,
        pollInterval: const Duration(milliseconds: 20),
      );
      final emitted = <BusinessStatus>[];
      final sub = repo
          .watchMyBusinesses('x')
          .listen((l) => emitted.add(l.single.business.status));
      addTearDown(sub.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(emitted, [BusinessStatus.beklemede, BusinessStatus.onaylandi]);
      // Onaylandıktan sonra yoklama durur.
      final after = http.requests.length;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(http.requests.length, after);
    });

    test('watch: bekleyen yoksa tek okuma', () async {
      final http = _Http((_) => _json([_bizRow()]));
      final repo = SupabaseBusinessRepository(
        http.client,
        pollInterval: const Duration(milliseconds: 10),
      );
      final sub = repo.watchMyBusinesses('x').listen((_) {});
      addTearDown(sub.cancel);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(http.requests, hasLength(1));
    });
  });

  group('SupabaseBusinessOrderRepository', () {
    Map<String, dynamic> orderRow({
      String durum = 'odendi',
      String gorunen = 'gelmedi',
      String? musteri = 'Deniz K.',
    }) => {
      'id': '00000000-0000-4000-8000-0000000000a1',
      'bag_id': _bag,
      'baslik': 'Sürpriz ekmek paketi',
      'musteri_ad': musteri,
      'adet': 2,
      'tutar': '120.00',
      'birim_fiyat': '60.00',
      'teslim_baslangic': '2026-11-12T16:00:00+00:00',
      'teslim_bitis': '2026-11-12T17:00:00+00:00',
      'tarih': '2026-11-12',
      'durum': durum,
      'gorunen_durum': gorunen,
      'odeme_yontemi': 'online',
      'odeme_durumu': 'alindi',
      'olusturma_zamani': '2026-11-12T08:00:00+00:00',
      'teslim_zamani': null,
    };

    test('getOrders: UTC aralık, gorunen_durum, kısa ad', () async {
      final http = _Http((_) => _json([orderRow(), orderRow(musteri: null)]));
      final repo = SupabaseBusinessOrderRepository(http.client);
      final orders = await repo.getOrders(
        _biz,
        from: DateTime(2026, 11, 12),
        to: DateTime(2026, 11, 13),
      );
      expect(http.requests.single.url.path, endsWith('/rpc/business_orders'));
      expect(http.bodyOf(0), {
        'p_business_id': _biz,
        // Türkiye 00:00 → önceki gün 21:00 UTC
        'p_baslangic': '2026-11-11T21:00:00.000Z',
        'p_bitis': '2026-11-12T21:00:00.000Z',
      });
      expect(orders.first.status, OrderStatus.gelmedi);
      expect(orders.first.customerName, 'Deniz K.');
      expect(orders.last.customerName, '');
      expect(orders.first.pickupStart, DateTime(2026, 11, 12, 19));
      expect(orders.first.pickupCode, isEmpty);
      expect(orders.first.quantity, 2);
      expect(orders.first.totalPrice, 120);
      expect(orders.first.businessId, _biz);
    });

    test('mapper: teslim_zamani dolu', () {
      final row = orderRow(durum: 'teslim_edildi', gorunen: 'teslim_edildi')
        ..['teslim_zamani'] = '2026-11-12T16:30:00+00:00';
      final order = businessOrderFromRow(row, businessId: _biz);
      expect(order.pickedUpAt, DateTime(2026, 11, 12, 19, 30));
    });

    Map<String, dynamic> earningsRow() => {
      'ay': '2026-11-01',
      'teslim_siparis_sayisi': 3,
      'teslim_paket_adedi': 4,
      'teslim_brut': '240.00',
      'teslim_net': '204.00',
      'gelmedi_siparis_sayisi': 1,
      'gelmedi_paket_adedi': 1,
      'gelmedi_brut': '60.00',
      'gelmedi_net': '51.00',
      'brut_tutar': '300.00',
      'komisyon_tutar': '45.00',
      'net_kazanc': '255.00',
    };

    test('getEarnings: p_ay ayın ilk günü, iki kalem ayrı', () async {
      final http = _Http((_) => _json(earningsRow()));
      final repo = SupabaseBusinessOrderRepository(http.client);
      final earnings = await repo.getEarnings(_biz, DateTime(2026, 11));
      expect(http.requests.single.url.path, endsWith('/rpc/business_earnings'));
      expect(http.bodyOf(0), {'p_business_id': _biz, 'p_ay': '2026-11-01'});
      expect(earnings.month, DateTime(2026, 11));
      expect(earnings.delivered.orderCount, 3);
      expect(earnings.delivered.bagCount, 4);
      expect(earnings.delivered.net, 204);
      expect(earnings.noShow.gross, 60);
      expect(earnings.noShow.net, 51);
      expect(earnings.net, 255);
      expect(earnings.commission, 45);
    });

    test('GB003 → EarningsForbiddenException', () async {
      final repo = SupabaseBusinessOrderRepository(
        _Http((_) => _error('GB003')).client,
      );
      await expectLater(
        repo.getEarnings(_biz, DateTime(2026, 11)),
        throwsA(isA<EarningsForbiddenException>()),
      );
    });

    test('diğer hata olduğu gibi yükselir', () async {
      final repo = SupabaseBusinessOrderRepository(
        _Http((_) => _error('GB002')).client,
      );
      await expectLater(
        repo.getEarnings(_biz, DateTime(2026, 11)),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('GB hata eşleme', () {
    PostgrestException pg(String code) =>
        PostgrestException(message: 'x', code: code);

    test('kodlar → istisna türleri ve mesajlar', () {
      expect(
        bagWriteExceptionFromPostgrest(pg('GB002')),
        isA<NotBusinessMemberException>(),
      );
      expect(
        bagWriteExceptionFromPostgrest(pg('42501')),
        isA<NotBusinessMemberException>(),
      );
      expect(
        bagWriteExceptionFromPostgrest(pg('GB008')),
        isA<BusinessNotApprovedException>(),
      );
      expect(
        bagWriteExceptionFromPostgrest(pg('GB009')),
        isA<BagDayException>(),
      );
      expect(
        bagWriteExceptionFromPostgrest(pg('GB010')),
        isA<BagEndInPastException>(),
      );
      expect(
        bagWriteExceptionFromPostgrest(pg('GB011')),
        isA<BagLockedAfterSaleException>(),
      );
      expect(
        bagWriteExceptionFromPostgrest(pg('GB012')),
        isA<BagNotFoundForBusinessException>(),
      );
      // Eşlenmeyenler (oturum yok, geçersiz parametre) null.
      expect(bagWriteExceptionFromPostgrest(pg('GB001')), isNull);
      expect(bagWriteExceptionFromPostgrest(pg('22023')), isNull);
    });

    test('GB011 mesajı fiyat/saat kilidini anlatır', () {
      expect(
        bagWriteErrorMessage(
          const BagLockedAfterSaleException(),
          fallback: 'x',
        ),
        contains('fiyat ve teslim saatleri değiştirilemez'),
      );
      expect(bagWriteErrorMessage(StateError('a'), fallback: 'genel'), 'genel');
    });
  });

  group('SupabaseBusinessBagRepository', () {
    BagDraft draft({double price = 60, int quantity = 5}) => BagDraft(
      description: ' Günün ekmekleri ',
      quantity: quantity,
      originalPrice: 180,
      price: price,
      pickupStart: DateTime(2026, 11, 12, 19),
      pickupEnd: DateTime(2026, 11, 12, 20),
      tags: {'vegan'},
    );

    SupabaseBusinessBagRepository repo(_Http http) =>
        SupabaseBusinessBagRepository(http.client, clock: () => now);

    test('getTodayBag: bag_listings süzgeci', () async {
      final http = _Http((_) => _json([_bagRow()]));
      final bag = await repo(http).getTodayBag(_biz);
      expect(bag!.soldCount, 2);
      final query = http.requests.single.url.queryParameters;
      expect(http.requests.single.url.path, endsWith('/bag_listings'));
      expect(query['business_id'], 'eq.$_biz');
      expect(query['bugun'], 'eq.true');
    });

    test('publishBag: yalnızca izinli sütunlar, UTC saatler', () async {
      final http = _Http((request) {
        final path = request.url.path;
        if (path.endsWith('/bag_listings')) {
          // Önce bugün paket yok, insert sonrası okuma paketi döner.
          return request.url.queryParameters.containsKey('bugun')
              ? _json([])
              : _json(_bagRow());
        }
        if (path.endsWith('/businesses')) return _json({'kategori': 'firin'});
        return _json({'id': _bag}, 201);
      });
      final bag = await repo(http).publishBag(_biz, draft());
      expect(bag.id, _bag);
      final insert = http.requests.firstWhere((r) => r.method == 'POST');
      expect(insert.url.path, endsWith('/bags'));
      final body = jsonDecode(insert.body);
      final row = (body is List ? body.single : body) as Map<String, dynamic>;
      expect(row.keys.toSet(), {
        'business_id',
        'baslik',
        'aciklama',
        'normal_fiyat',
        'satis_fiyati',
        'adet',
        'teslim_baslangic',
        'teslim_bitis',
        'etiketler',
      });
      expect(row['baslik'], 'Sürpriz ekmek paketi');
      expect(row['aciklama'], 'Günün ekmekleri');
      expect(row['teslim_baslangic'], '2026-11-12T16:00:00.000Z');
      expect(row['teslim_bitis'], '2026-11-12T17:00:00.000Z');
      expect(row['etiketler'], ['vegan']);
      expect(row.containsKey('kalan_adet'), isFalse);
      expect(row.containsKey('tarih'), isFalse);
    });

    test(
      'publishBag: geçersiz taslak ağa çıkmaz; bugün paket varsa StateError',
      () async {
        final http = _Http((_) => _json([_bagRow()]));
        await expectLater(
          repo(http).publishBag(_biz, draft(price: 180)),
          throwsA(isA<BagDraftException>()),
        );
        expect(http.requests, isEmpty);
        await expectLater(
          repo(http).publishBag(_biz, draft()),
          throwsStateError,
        );
      },
    );

    test('GB008–GB011 insert/update hataları eşlenir', () async {
      Future<void> expectInsertError(String code, Matcher matcher) async {
        final http = _Http((request) {
          final path = request.url.path;
          if (path.endsWith('/bag_listings')) return _json([]);
          if (path.endsWith('/businesses')) return _json({'kategori': 'firin'});
          return _error(code);
        });
        await expectLater(
          repo(http).publishBag(_biz, draft()),
          throwsA(matcher),
        );
      }

      await expectInsertError('GB008', isA<BusinessNotApprovedException>());
      await expectInsertError('GB009', isA<BagDayException>());
      await expectInsertError('GB010', isA<BagEndInPastException>());
      await expectInsertError('42501', isA<NotBusinessMemberException>());
    });

    test('updateBag: GB011 → BagLockedAfterSaleException', () async {
      final http = _Http((request) {
        if (request.method == 'GET') return _json(_bagRow());
        return _error('GB011');
      });
      await expectLater(
        repo(http).updateBag(_bag, draft(price: 50)),
        throwsA(isA<BagLockedAfterSaleException>()),
      );
      final patch = http.requests.firstWhere((r) => r.method == 'PATCH');
      final body = jsonDecode(patch.body) as Map<String, dynamic>;
      expect(body.keys, isNot(contains('business_id')));
      expect(body.keys, isNot(contains('tarih')));
      expect(patch.url.queryParameters['id'], 'eq.$_bag');
    });

    test('updateBag: adet satılandan az olamaz (ağa çıkmaz)', () async {
      final http = _Http((_) => _json(_bagRow()));
      await expectLater(
        repo(http).updateBag(_bag, draft(quantity: 1)),
        throwsA(isA<BagDraftException>()),
      );
      expect(http.requests.where((r) => r.method != 'GET'), isEmpty);
    });

    test(
      'addQuantity → add_bag_quantity, sonra paket yeniden okunur',
      () async {
        final http = _Http((request) {
          if (request.url.path.endsWith('/rpc/add_bag_quantity')) {
            return _json(7);
          }
          return _json(_bagRow(adet: 7, kalan: 5));
        });
        final bag = await repo(http).addQuantity(_bag, 2);
        expect(http.bodyOf(0), {'p_bag_id': _bag, 'p_adet': 2});
        expect((bag.totalCount, bag.remainingCount), (7, 5));
      },
    );

    test('addQuantity: GB012 / GB002 eşlenir, 22023 olduğu gibi', () async {
      await expectLater(
        repo(_Http((_) => _error('GB012'))).addQuantity(_bag, 1),
        throwsA(isA<BagNotFoundForBusinessException>()),
      );
      await expectLater(
        repo(_Http((_) => _error('GB002'))).addQuantity(_bag, 1),
        throwsA(isA<NotBusinessMemberException>()),
      );
      await expectLater(
        repo(_Http((_) => _error('22023'))).addQuantity(_bag, 1),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        repo(_Http((_) => _json(0))).addQuantity(_bag, 0),
        throwsArgumentError,
      );
    });

    test('copyYesterday: dünün paketi, saatler bugüne taşınır', () async {
      final yesterday = _bagRow()
        ..['teslim_baslangic'] = '2026-11-11T16:00:00+00:00'
        ..['teslim_bitis'] = '2026-11-11T17:00:00+00:00';
      final http = _Http((_) => _json([yesterday]));
      final copy = (await repo(http).copyYesterday(_biz))!;
      expect(
        http.requests.single.url.queryParameters['tarih'],
        'eq.2026-11-11',
      );
      expect(copy.pickupStart, DateTime(2026, 11, 12, 19));
      expect(copy.price, 60);
      expect(copy.tags, {'vegan'});
      expect(await repo(_Http((_) => _json([]))).copyYesterday(_biz), isNull);
    });
  });

  group('Bag etiket kullanımı', () {
    test('BagTags.all sırası sabit (insert etiketler sırası)', () {
      expect(BagTags.all, ['vegan', 'vejetaryen', 'glutensiz']);
      expect(BagCategory.firin.name, 'firin');
    });
  });
}
