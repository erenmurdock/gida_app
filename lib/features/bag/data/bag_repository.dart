import '../../../core/utils/geo.dart';
import '../../search/domain/search_filters.dart';
import '../domain/bag.dart';

/// Paket verisinin kaynağı: mock veya Supabase (`bagRepositoryProvider`).
abstract interface class BagRepository {
  /// Kullanıcının yakınındaki, bugünkü paketler (tükenen ve kapananlar dahil;
  /// kart durumu istemcide). Supabase'de [location] zorunludur (`nearby_bags`
  /// RPC'si); mock yok sayar.
  Future<List<Bag>> getNearbyBags({GeoPoint? location});

  /// Filtreye uyan, rezerve edilebilir paketler. Supabase'de süzme ve sıralama
  /// sunucuda (`search_bags`); mock aynı kuralları istemcide uygular. [now]
  /// yalnızca mock içindir (sunucu kendi saatini kullanır).
  Future<List<Bag>> searchBags(
    SearchFilters filters, {
    required GeoPoint location,
    required DateTime now,
  });

  /// Tek bir paket; bulunamazsa `null`.
  Future<Bag?> getBagById(String id);
}
