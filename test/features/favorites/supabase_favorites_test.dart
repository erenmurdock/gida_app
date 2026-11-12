import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/bag_repository.dart';
import 'package:gida_app/features/bag/data/supabase_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/business/data/business_repository.dart';
import 'package:gida_app/features/business/data/supabase_business_repository.dart';
import 'package:gida_app/features/business/domain/business.dart';
import 'package:gida_app/features/business/presentation/providers/business_providers.dart';
import 'package:gida_app/features/favorites/data/favorite_row_mapper.dart';
import 'package:gida_app/features/favorites/data/favorites_failure.dart';
import 'package:gida_app/features/favorites/data/favorites_repository.dart';
import 'package:gida_app/features/favorites/data/mock_favorites_repository.dart';
import 'package:gida_app/features/favorites/data/supabase_favorites_repository.dart';
import 'package:gida_app/features/favorites/presentation/providers/favorites_providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _biz1 = '00000000-0000-4000-8000-000000000001';
const _biz2 = '00000000-0000-4000-8000-000000000002';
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
}

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

SupabaseFavoritesRepository _repo(_Http http, {String? user = _user}) =>
    SupabaseFavoritesRepository(http.client, currentUserId: () => user);

void main() {
  group('favoritesFromRows', () {
    test('satırlar işletme → bildirim eşlemesine döner', () {
      expect(
        favoritesFromRows([
          {'business_id': _biz1, 'bildirim': false, 'olusturma_zamani': 'x'},
          {'business_id': _biz2, 'bildirim': true, 'olusturma_zamani': 'x'},
        ]),
        {_biz1: false, _biz2: true},
      );
    });

    test('bildirim null ise açık sayılır', () {
      expect(
        favoritesFromRows([
          {'business_id': _biz1, 'bildirim': null},
        ]),
        {_biz1: true},
      );
    });

    test('sütun listesi select * içermez', () {
      expect(favoriteColumns, isNot(contains('*')));
    });
  });

  group('favoritesFailureFromPostgrest', () {
    test('RLS (onaysız işletme) anlaşılır mesaj verir', () {
      final failure = favoritesFailureFromPostgrest(
        const PostgrestException(
          message: 'new row violates row-level security policy',
          code: '42501',
        ),
      );
      expect(failure.message, 'Bu işletme şu an favorilere eklenemiyor.');
    });

    test('olmayan işletme ve genel hata', () {
      expect(
        favoritesFailureFromPostgrest(
          const PostgrestException(message: 'fk', code: '23503'),
        ).message,
        'İşletme bulunamadı.',
      );
      expect(
        favoritesFailureFromPostgrest(const PostgrestException(message: 'boom'))
            .message,
        contains('güncellenemedi'),
      );
    });
  });

  group('SupabaseFavoritesRepository', () {
    test('getFavorites kendi satırlarını sütunları açık okur', () async {
      final http = _Http(
        (_) => _json([
          {'business_id': _biz1, 'bildirim': true, 'olusturma_zamani': 't'},
          {'business_id': _biz2, 'bildirim': false, 'olusturma_zamani': 't'},
        ]),
      );
      final repo = _repo(http);

      expect(await repo.getFavorites(), {_biz1: true, _biz2: false});
      expect(await repo.getFavoriteBusinessIds(), {_biz1, _biz2});

      final request = http.requests.first;
      expect(request.method, 'GET');
      expect(request.url.path, '/rest/v1/favorites');
      expect(
        request.url.queryParameters['select'],
        'business_id, bildirim, olusturma_zamani'.replaceAll(' ', ''),
      );
    });

    test('toggle: favoride değilse önce silmeyi dener, sonra ekler', () async {
      final http = _Http((r) => r.method == 'DELETE' ? _json([]) : _created());
      final repo = _repo(http);

      expect(await repo.toggleFavorite(_biz1), isTrue);

      expect(http.requests.map((r) => r.method), ['DELETE', 'POST']);
      final post = http.requests.last;
      expect(jsonDecode(post.body), {'user_id': _user, 'business_id': _biz1});
      // bildirim gönderilmez: tablo varsayılanı (true) geçerli.
      expect(post.body, isNot(contains('bildirim')));
    });

    test('toggle: favorideyse siler, eklemez', () async {
      final http = _Http(
        (r) => _json([
          {'business_id': _biz1},
        ]),
      );
      final repo = _repo(http);

      expect(await repo.toggleFavorite(_biz1), isFalse);

      expect(http.requests.map((r) => r.method), ['DELETE']);
      final query = http.requests.single.url.queryParameters;
      expect(query['user_id'], 'eq.$_user');
      expect(query['business_id'], 'eq.$_biz1');
    });

    test('toggle: yarış sonucu çift kayıt hatası yok sayılır', () async {
      final http = _Http(
        (r) => r.method == 'DELETE'
            ? _json([])
            : _json({'code': '23505', 'message': 'duplicate'}, 409),
      );
      expect(await _repo(http).toggleFavorite(_biz1), isTrue);
    });

    test(
      'toggle: onaysız işletme (RLS) Türkçe mesajla başarısız olur',
      () async {
        final http = _Http(
          (r) => r.method == 'DELETE'
              ? _json([])
              : _json({
                  'code': '42501',
                  'message': 'new row violates row-level security policy',
                }, 403),
        );
        await expectLater(
          _repo(http).toggleFavorite(_biz1),
          throwsA(
            isA<FavoritesFailure>().having(
              (e) => e.message,
              'message',
              'Bu işletme şu an favorilere eklenemiyor.',
            ),
          ),
        );
      },
    );

    test('ağ hatası genel Türkçe mesaja çevrilir', () async {
      final client = SupabaseClient(
        'http://localhost',
        'anon',
        httpClient: MockClient((_) async => throw const FormatException('x')),
      );
      final repo = SupabaseFavoritesRepository(
        client,
        currentUserId: () => _user,
      );
      await expectLater(repo.getFavorites(), throwsA(isA<FavoritesFailure>()));
    });

    test('oturum yoksa ekleme/silme giriş ister, istek atılmaz', () async {
      final http = _Http((_) => _json([]));
      await expectLater(
        _repo(http, user: null).toggleFavorite(_biz1),
        throwsA(isA<FavoritesFailure>()),
      );
      expect(http.requests, isEmpty);
    });

    test('setNotify yalnızca bildirim sütununu günceller', () async {
      final http = _Http((_) => _created());
      await _repo(http).setNotify(_biz1, false);

      final request = http.requests.single;
      expect(request.method, 'PATCH');
      expect(jsonDecode(request.body), {'bildirim': false});
      expect(request.url.queryParameters['business_id'], 'eq.$_biz1');
      expect(request.url.queryParameters['user_id'], 'eq.$_user');
    });

    test('getNotify: satır yoksa false', () async {
      expect(await _repo(_Http((_) => _json([]))).getNotify(_biz1), isFalse);
      expect(
        await _repo(
          _Http(
            (_) => _json([
              {'bildirim': true},
            ]),
          ),
        ).getNotify(_biz1),
        isTrue,
      );
    });
  });

  group('FavoritesNotifier (iyimser güncelleme ve geri alma)', () {
    ProviderContainer containerWith(FavoritesRepository repo) {
      final container = ProviderContainer(
        overrides: [favoritesRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('ekleme başarısızsa durum geri alınır ve hata yükselir', () async {
      final container = containerWith(_FailingRepo(failToggle: true));
      await container.read(favoritesProvider.future);
      final notifier = container.read(favoritesProvider.notifier);

      final future = notifier.setFavorite(_biz1, true);
      // İyimser: hata gelmeden önce favoride görünür.
      expect(container.read(favoritesProvider).value, {_biz1: true});
      await expectLater(future, throwsA(isA<FavoritesFailure>()));
      expect(container.read(favoritesProvider).value, isEmpty);
    });

    test('bildirim güncellemesi başarısızsa eski değer döner', () async {
      final container = containerWith(
        _FailingRepo(initial: {_biz1: true}, failNotify: true),
      );
      await container.read(favoritesProvider.future);
      final notifier = container.read(favoritesProvider.notifier);

      final future = notifier.setNotify(_biz1, false);
      expect(container.read(favoritesProvider).value, {_biz1: false});
      await expectLater(future, throwsA(isA<FavoritesFailure>()));
      expect(container.read(favoritesProvider).value, {_biz1: true});
    });

    test('çıkarma başarısızsa işletme listeye geri döner', () async {
      final container = containerWith(
        _FailingRepo(initial: {_biz1: false}, failToggle: true),
      );
      await container.read(favoritesProvider.future);
      final notifier = container.read(favoritesProvider.notifier);

      await expectLater(
        notifier.setFavorite(_biz1, false),
        throwsA(isA<FavoritesFailure>()),
      );
      expect(container.read(favoritesProvider).value, {_biz1: false});
    });

    test('başarılı ekleme/çıkarma/bildirim', () async {
      final container = containerWith(
        MockFavoritesRepository(delay: Duration.zero),
      );
      await container.read(favoritesProvider.future);
      final notifier = container.read(favoritesProvider.notifier);

      await notifier.setFavorite(_biz1, true);
      await notifier.setNotify(_biz1, false);
      expect(container.read(favoritesProvider).value, {_biz1: false});
      await notifier.setFavorite(_biz1, false);
      expect(container.read(favoritesProvider).value, isEmpty);
    });
  });

  group('Favoriler ekranı verisi', () {
    final now = DateTime(2026, 11, 12, 15);
    Bag bag(String id, String businessId, {DateTime? start, int left = 3}) =>
        Bag(
          id: id,
          businessId: businessId,
          businessName: 'İşletme',
          description: '',
          category: BagCategory.firin,
          pickupStart: start ?? DateTime(2026, 11, 12, 18),
          pickupEnd: (start ?? DateTime(2026, 11, 12, 18)).add(
            const Duration(hours: 1),
          ),
          originalPrice: 100,
          price: 40,
          remainingCount: left,
          createdAt: now,
          address: '',
          latitude: 40.99,
          longitude: 29.03,
          rating: 4,
          reviewCount: 1,
        );

    test('yarıçap dışındaki favorinin bugünkü paketi de görünür; '
        'nearbyBags kullanılmaz; favori olmayanın paketi süzülür', () async {
      final bags = _FakeBags([
        bag('b1', _biz1),
        bag('b2', _biz2),
        bag('b3', 'baska-isletme'),
        // Rezervasyonu kapanmış (bitişe 30 dk'dan az) paket gösterilmez.
        bag('b4', _biz2, start: DateTime(2026, 11, 12, 14)),
      ]);
      final businesses = _FakeBusinesses({_biz1, _biz2, 'baska-isletme'});
      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          bagRepositoryProvider.overrideWithValue(bags),
          businessRepositoryProvider.overrideWithValue(businesses),
          favoritesRepositoryProvider.overrideWithValue(
            MockFavoritesRepository(
              delay: Duration.zero,
              initialFavorites: {_biz1, _biz2},
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(favoritesProvider.future);
      await container.read(favoriteBusinessListProvider.future);
      await container.read(favoriteTodayBagsProvider.future);

      final items = container.read(favoriteBusinessesProvider).requireValue;
      expect(items.map((i) => i.business.id), unorderedEquals([_biz1, _biz2]));
      final byId = {for (final i in items) i.business.id: i};
      expect(byId[_biz1]!.todayBags.map((b) => b.id), ['b1']);
      expect(byId[_biz2]!.todayBags.map((b) => b.id), ['b2']);

      // Tek sorgu, yalnızca favori id'leri; nearby_bags çağrılmaz.
      expect(bags.requestedIds, [
        {_biz1, _biz2},
      ]);
      expect(businesses.requestedIds, [
        {_biz1, _biz2},
      ]);
      expect(bags.nearbyCalls, 0);
    });

    test('favori yoksa sorgu atılmaz', () async {
      final bags = _FakeBags([]);
      final businesses = _FakeBusinesses({});
      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          bagRepositoryProvider.overrideWithValue(bags),
          businessRepositoryProvider.overrideWithValue(businesses),
          favoritesRepositoryProvider.overrideWithValue(
            MockFavoritesRepository(delay: Duration.zero),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(favoritesProvider.future);
      await container.read(favoriteBusinessListProvider.future);
      await container.read(favoriteTodayBagsProvider.future);

      expect(container.read(favoriteBusinessesProvider).requireValue, isEmpty);
      expect(bags.requestedIds, isEmpty);
      expect(businesses.requestedIds, isEmpty);
    });
  });

  group('Supabase okuma sorguları (ağsız)', () {
    test('bag_listings: business_id in (...) ve bugun = true', () async {
      final http = _Http((_) => _json([]));
      final repo = SupabaseBagRepository(http.client);

      expect(await repo.getTodayBagsOfBusinesses({_biz1, _biz2}), isEmpty);

      final request = http.requests.single;
      expect(request.url.path, '/rest/v1/bag_listings');
      final query = request.url.queryParameters;
      expect(query['business_id'], 'in.("$_biz1","$_biz2")');
      expect(query['bugun'], 'eq.true');
      expect(query['select'], isNot(contains('*')));
    });

    test('bag_listings: boş küme istek atmaz', () async {
      final http = _Http((_) => _json([]));
      await SupabaseBagRepository(http.client).getTodayBagsOfBusinesses({});
      expect(http.requests, isEmpty);
    });

    test('business_listings: id in (...)', () async {
      final http = _Http(
        (_) => _json([
          {
            'id': _biz1,
            'ad': 'Moda Fırını',
            'adres': 'Moda',
            'kategori': 'firin',
            'lat': 40.98,
            'lng': 29.03,
            'puan': '4.50',
            'degerlendirme_sayisi': 12,
            'olusturma_zamani': '2026-10-01T09:00:00+00:00',
          },
        ]),
      );
      final repo = SupabaseBusinessRepository(http.client);

      final result = await repo.getBusinessesByIds({_biz1, _biz2});

      expect(result.single.name, 'Moda Fırını');
      expect(result.single.rating, 4.5);
      final request = http.requests.single;
      expect(request.url.path, '/rest/v1/business_listings');
      expect(request.url.queryParameters['id'], 'in.("$_biz1","$_biz2")');
    });
  });
}

http.Response _created() => http.Response('', 201);

class _FailingRepo implements FavoritesRepository {
  _FailingRepo({
    Map<String, bool> initial = const {},
    this.failToggle = false,
    this.failNotify = false,
  }) : _favorites = {...initial};

  final Map<String, bool> _favorites;
  final bool failToggle;
  final bool failNotify;

  @override
  Future<Map<String, bool>> getFavorites() async => {..._favorites};

  @override
  Future<Set<String>> getFavoriteBusinessIds() async => _favorites.keys.toSet();

  @override
  Future<bool> toggleFavorite(String businessId) async {
    if (failToggle) throw const FavoritesFailure('hata');
    return !_favorites.containsKey(businessId);
  }

  @override
  Future<void> setNotify(String businessId, bool notify) async {
    if (failNotify) throw const FavoritesFailure('hata');
  }

  @override
  Future<bool> getNotify(String businessId) async =>
      _favorites[businessId] ?? false;
}

class _FakeBags implements BagRepository {
  _FakeBags(this._bags);

  final List<Bag> _bags;
  final requestedIds = <Set<String>>[];
  int nearbyCalls = 0;

  @override
  Future<List<Bag>> getTodayBagsOfBusinesses(Set<String> businessIds) async {
    requestedIds.add(businessIds);
    return [
      for (final b in _bags)
        if (businessIds.contains(b.businessId)) b,
    ];
  }

  @override
  Future<List<Bag>> getNearbyBags({GeoPoint? location}) async {
    nearbyCalls++;
    return const [];
  }

  @override
  Future<Bag?> getBagById(String id) async => null;

  @override
  Future<List<Bag>> searchBags(
    dynamic filters, {
    required GeoPoint location,
    required DateTime now,
  }) async => const [];
}

class _FakeBusinesses implements BusinessRepository {
  _FakeBusinesses(this._known);

  final Set<String> _known;
  final requestedIds = <Set<String>>[];

  Business _business(String id) => Business(
    id: id,
    name: 'İşletme $id',
    category: BagCategory.firin,
    address: '',
    latitude: 39.93,
    longitude: 32.86,
    rating: 4,
    reviewCount: 1,
    createdAt: DateTime(2026, 11, 12),
  );

  @override
  Future<List<Business>> getBusinessesByIds(Set<String> ids) async {
    requestedIds.add(ids);
    return [
      for (final id in ids)
        if (_known.contains(id)) _business(id),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
