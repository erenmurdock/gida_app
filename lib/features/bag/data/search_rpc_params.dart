import '../../../core/utils/geo.dart';
import '../../search/domain/search_filters.dart';

/// `nearby_bags` / `search_bags` için varsayılan yarıçap (metre); sunucudaki
/// varsayılanla aynı. Mesafe filtresi "sınırsız" iken de bu kullanılır.
const defaultRadiusM = 10000.0;

/// `nearby_bags` RPC parametreleri.
Map<String, dynamic> nearbyRpcParams(GeoPoint location) => {
  'p_lat': location.latitude,
  'p_lng': location.longitude,
  'p_yaricap_m': defaultRadiusM,
};

/// [SearchFilters] → `search_bags` RPC parametreleri. Süzme sunucuda yapılır;
/// boş filtreler `null` gönderilir.
Map<String, dynamic> searchRpcParams(SearchFilters filters, GeoPoint location) {
  final query = filters.query.trim();
  return {
    ...nearbyRpcParams(location),
    if (filters.maxDistanceKm != null)
      'p_yaricap_m': filters.maxDistanceKm! * 1000,
    'p_metin': query.isEmpty ? null : query,
    'p_kategoriler': filters.categories.isEmpty
        ? null
        : [for (final c in filters.categories) c.name],
    'p_max_fiyat': filters.maxPrice,
    'p_simdi_alinabilir': filters.availableNow,
    'p_etiketler': filters.tags.isEmpty ? null : filters.tags.toList(),
    'p_siralama': switch (filters.sort) {
      SearchSort.distance => 'mesafe',
      SearchSort.price => 'fiyat',
      SearchSort.pickupTime => 'teslim_saati',
    },
  };
}
