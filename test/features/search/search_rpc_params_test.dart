import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/search_rpc_params.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/search/domain/search_filters.dart';

const _loc = GeoPoint(40.985, 29.027);

void main() {
  test('nearby: konum ve varsayılan yarıçap', () {
    expect(nearbyRpcParams(_loc), {
      'p_lat': 40.985,
      'p_lng': 29.027,
      'p_yaricap_m': 10000.0,
    });
  });

  test('filtresiz arama: boş değerler null, sınırsız mesafe = 10000 m', () {
    final p = searchRpcParams(const SearchFilters(), _loc);
    expect(p, {
      'p_lat': 40.985,
      'p_lng': 29.027,
      'p_yaricap_m': 10000.0,
      'p_metin': null,
      'p_kategoriler': null,
      'p_max_fiyat': null,
      'p_simdi_alinabilir': false,
      'p_etiketler': null,
      'p_siralama': 'mesafe',
    });
  });

  test('her alan RPC parametresine eşlenir', () {
    final p = searchRpcParams(
      const SearchFilters(
        query: '  simit  ',
        categories: {BagCategory.firin, BagCategory.kafe},
        maxPrice: 100,
        maxDistanceKm: 2.5,
        availableNow: true,
        tags: {'vegan'},
        sort: SearchSort.price,
      ),
      _loc,
    );
    expect(p['p_metin'], 'simit');
    expect(p['p_kategoriler'], unorderedEquals(['firin', 'kafe']));
    expect(p['p_max_fiyat'], 100);
    expect(p['p_yaricap_m'], 2500.0);
    expect(p['p_simdi_alinabilir'], true);
    expect(p['p_etiketler'], ['vegan']);
    expect(p['p_siralama'], 'fiyat');
  });

  test('sıralama değerleri sunucunun kabul ettiği üç metin', () {
    String sort(SearchSort s) =>
        searchRpcParams(SearchFilters(sort: s), _loc)['p_siralama'] as String;
    expect(sort(SearchSort.distance), 'mesafe');
    expect(sort(SearchSort.price), 'fiyat');
    expect(sort(SearchSort.pickupTime), 'teslim_saati');
  });

  test('yalnızca boşluktan oluşan metin null gönderilir', () {
    expect(
      searchRpcParams(const SearchFilters(query: '   '), _loc)['p_metin'],
      isNull,
    );
  });

  test('kategori adları DB enum değerleriyle aynı', () {
    expect(BagCategory.values.map((c) => c.name), [
      'firin',
      'pastane',
      'restoran',
      'market',
      'kafe',
    ]);
  });
}
