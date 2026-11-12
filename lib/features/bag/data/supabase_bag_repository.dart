import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/geo.dart';
import '../../search/domain/search_filters.dart';
import '../domain/bag.dart';
import 'bag_repository.dart';
import 'bag_row_mapper.dart';
import 'search_rpc_params.dart';

/// Paket okumaları: `nearby_bags` / `search_bags` RPC'leri ve `bag_listings`
/// görünümü (yalnızca onaylı işletmelerin paketleri; RLS + açık süzgeç).
/// Yazma (sipariş, `kalan_adet`) bu sınıfta YOK; sipariş RPC'leri sonraki aşama.
class SupabaseBagRepository implements BagRepository {
  SupabaseBagRepository(this._client);

  final SupabaseClient _client;

  /// Postgres `invalid_text_representation`: id uuid biçiminde değil
  /// (ör. mock'tan kalan `bag-1`). "Bulunamadı" sayılır.
  static const _invalidUuid = '22P02';

  @override
  Future<List<Bag>> getNearbyBags({GeoPoint? location}) async {
    if (location == null) {
      throw ArgumentError.notNull('location');
    }
    final rows = await _client.rpc<List<dynamic>>(
      'nearby_bags',
      params: nearbyRpcParams(location),
    );
    return _bags(rows);
  }

  @override
  Future<List<Bag>> searchBags(
    SearchFilters filters, {
    required GeoPoint location,
    required DateTime now,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      'search_bags',
      params: searchRpcParams(filters, location),
    );
    return _bags(rows);
  }

  @override
  Future<List<Bag>> getTodayBagsOfBusinesses(Set<String> businessIds) async {
    if (businessIds.isEmpty) return const [];
    final rows = await _client
        .from('bag_listings')
        .select(bagListingColumns)
        .inFilter('business_id', businessIds.toList())
        .eq('bugun', true)
        .order('teslim_baslangic');
    return _bags(rows);
  }

  @override
  Future<Bag?> getBagById(String id) async {
    try {
      final row = await _client
          .from('bag_listings')
          .select(bagListingColumns)
          .eq('id', id)
          .maybeSingle();
      return row == null ? null : bagFromRow(row);
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) return null;
      rethrow;
    }
  }

  List<Bag> _bags(List<dynamic> rows) => [
    for (final row in rows) bagFromRow(Map<String, dynamic>.from(row as Map)),
  ];
}
