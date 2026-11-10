import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/search/domain/bag_search.dart';
import 'package:gida_app/features/search/domain/search_filters.dart';
import 'package:gida_app/features/search/presentation/widgets/highlighted_text.dart';

void main() {
  final day = DateTime(2026, 11, 10);
  DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));

  late List<Bag> bags;

  setUpAll(() async {
    bags = await MockBagRepository(
      delay: Duration.zero,
      clock: () => at(15),
    ).getNearbyBags();
  });

  List<String> search(SearchFilters filters, {DateTime? now}) => searchBags(
    bags,
    filters,
    now: now ?? at(15),
    location: GeoPoint.moda,
  ).map((b) => b.id).toList();

  Set<String> searchSet(SearchFilters filters, {DateTime? now}) =>
      search(filters, now: now).toSet();

  test('filtresiz: yalnızca rezerve edilebilenler (tükenen hariç)', () {
    final ids = searchSet(const SearchFilters());
    expect(ids, hasLength(8));
    expect(ids, isNot(contains('bag-8'))); // tükendi
  });

  test('rezervasyonu kapanan paket listelenmez', () {
    // 18:00'de Altıyol Börekçisi (17:00–18:00) kapanmış.
    expect(
      searchSet(const SearchFilters(), now: at(18)),
      isNot(contains('bag-6')),
    );
  });

  group('arama metni', () {
    test('açıklamada', () {
      expect(searchSet(const SearchFilters(query: 'poğaça')), {
        'bag-1',
        'bag-5',
      });
    });

    test('işletme adında, büyük harfle', () {
      expect(searchSet(const SearchFilters(query: 'MODA FIRINI')), {
        'bag-1',
        'bag-9',
      });
    });

    test('kategori adında', () {
      expect(searchSet(const SearchFilters(query: 'pastane')), {'bag-2'});
    });

    test('Türkçe I/ı: "ISPANAK" ıspanaklıyı bulur, "ispanak" bulmaz', () {
      expect(searchSet(const SearchFilters(query: 'ISPANAK')), {'bag-6'});
      expect(searchSet(const SearchFilters(query: 'ispanak')), isEmpty);
    });

    test('birden çok kelimenin hepsi geçmeli', () {
      expect(searchSet(const SearchFilters(query: 'moda tatlı')), {'bag-9'});
    });
  });

  group('tek filtre', () {
    test('kategori', () {
      expect(searchSet(const SearchFilters(categories: {BagCategory.firin})), {
        'bag-1',
        'bag-6',
        'bag-9',
      });
      expect(
        searchSet(
          const SearchFilters(
            categories: {BagCategory.pastane, BagCategory.kafe},
          ),
        ),
        {'bag-2', 'bag-5'},
      );
    });

    test('en yüksek fiyat (dahil)', () {
      expect(searchSet(const SearchFilters(maxPrice: 60)), {
        'bag-1',
        'bag-5',
        'bag-6',
        'bag-9',
      });
    });

    test('en fazla mesafe', () {
      expect(searchSet(const SearchFilters(maxDistanceKm: 0.65)), {
        'bag-1',
        'bag-9',
        'bag-2',
      });
    });

    test('şimdi alınabilir: teslim başlamış ve bitmemiş', () {
      expect(search(const SearchFilters(availableNow: true)), isEmpty);
      // 18:40: Kahveci (18:30–19:30) açık; Börekçi (17–18) bitti.
      expect(
        searchSet(const SearchFilters(availableNow: true), now: at(18, 40)),
        {'bag-5'},
      );
    });

    test('etiket: hepsi sağlanmalı', () {
      expect(searchSet(const SearchFilters(tags: {BagTags.vegan})), {'bag-5'});
      expect(searchSet(const SearchFilters(tags: {BagTags.glutensiz})), {
        'bag-4',
      });
      // Bu ikisine birden sahip tek paket (Manav) tükendi.
      expect(
        searchSet(
          const SearchFilters(tags: {BagTags.vegan, BagTags.glutensiz}),
        ),
        isEmpty,
      );
    });
  });

  test('filtreler birlikte', () {
    expect(
      searchSet(
        const SearchFilters(categories: {BagCategory.firin}, maxPrice: 50),
      ),
      {'bag-6', 'bag-9'},
    );
    expect(
      searchSet(
        const SearchFilters(
          query: 'moda',
          tags: {BagTags.vejetaryen},
          maxDistanceKm: 1,
          maxPrice: 50,
        ),
      ),
      {'bag-9'},
    );
  });

  group('sıralama', () {
    test('yakınlık (varsayılan)', () {
      final ids = search(const SearchFilters());
      expect(ids.take(2).toSet(), {'bag-1', 'bag-9'}); // 0,4 km
      expect(ids.last, 'bag-7'); // 1,6 km
      final distances = [
        for (final id in ids)
          GeoPoint.moda.distanceKmTo(
            bags.firstWhere((b) => b.id == id).location,
          ),
      ];
      expect(distances, [...distances]..sort());
    });

    test('fiyat', () {
      expect(search(const SearchFilters(sort: SearchSort.price)).take(4), [
        'bag-9', // 45
        'bag-6', // 50
        'bag-5', // 55
        'bag-1', // 60
      ]);
    });

    test('teslim saati', () {
      expect(search(const SearchFilters(sort: SearchSort.pickupTime)).take(3), [
        'bag-6', // 17:00
        'bag-5', // 18:30
        'bag-1', // 19:00
      ]);
    });
  });

  group('SearchFilters', () {
    test('aktif filtre sayısı', () {
      expect(const SearchFilters(query: 'x').activeCount, 0);
      expect(const SearchFilters(sort: SearchSort.price).activeCount, 0);
      expect(
        const SearchFilters(
          categories: {BagCategory.firin, BagCategory.kafe},
          maxPrice: 100,
          maxDistanceKm: 2,
          availableNow: true,
          tags: {BagTags.vegan},
        ).activeCount,
        6,
      );
    });

    test('boş durum ve temizleme', () {
      expect(const SearchFilters().isEmpty, isTrue);
      expect(const SearchFilters(query: '  ').isEmpty, isTrue);
      expect(const SearchFilters(query: 'a').isEmpty, isFalse);
      final cleared = const SearchFilters(
        query: 'poğaça',
        maxPrice: 100,
        sort: SearchSort.price,
      ).withoutFilters();
      expect(cleared, const SearchFilters(query: 'poğaça'));
    });

    test('değer eşitliği (küme sırası önemsiz)', () {
      expect(
        const SearchFilters(tags: {BagTags.vegan, BagTags.glutensiz}),
        const SearchFilters(tags: {BagTags.glutensiz, BagTags.vegan}),
      );
      expect(
        const SearchFilters(maxPrice: 100),
        isNot(const SearchFilters(maxPrice: 150)),
      );
    });
  });

  test('vurgu parçaları', () {
    expect(HighlightedText.segments('Günün ekmek ve poğaçaları', 'POĞAÇA'), [
      ('Günün ekmek ve ', false),
      ('poğaça', true),
      ('ları', false),
    ]);
  });
}
