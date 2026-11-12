import 'package:supabase_flutter/supabase_flutter.dart';

import 'favorite_row_mapper.dart';
import 'favorites_failure.dart';
import 'favorites_repository.dart';

/// Supabase `favorites` tablosu. RLS: kullanıcı yalnızca kendi satırlarını
/// okur/ekler/siler, yalnızca `bildirim`'i günceller; ekleme yalnızca onaylı
/// işletmeye. Hatalar [FavoritesFailure] olarak (Türkçe mesajla) yükselir.
class SupabaseFavoritesRepository implements FavoritesRepository {
  SupabaseFavoritesRepository(this._client, {String? Function()? currentUserId})
    : _currentUserId = currentUserId ?? (() => _client.auth.currentUser?.id);

  final SupabaseClient _client;
  final String? Function() _currentUserId;

  static const _table = 'favorites';
  static const _duplicateKey = '23505';

  String get _userId =>
      _currentUserId() ??
      (throw const FavoritesFailure(
        'Favorilere eklemek için giriş yapmalısın.',
      ));

  /// Postgrest hatalarını [FavoritesFailure]'a, ağ hatalarını genel mesaja çevirir.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FavoritesFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw favoritesFailureFromPostgrest(e);
    } on Exception {
      throw favoritesFailureFromPostgrest(
        const PostgrestException(message: ''),
      );
    }
  }

  @override
  Future<Map<String, bool>> getFavorites() => _guard(() async {
    final rows = await _client
        .from(_table)
        .select(favoriteColumns)
        .order('olusturma_zamani');
    return favoritesFromRows(rows);
  });

  @override
  Future<Set<String>> getFavoriteBusinessIds() async =>
      (await getFavorites()).keys.toSet();

  /// Önce silmeyi dener (silinen satır dönerse favoriden çıkmıştır), yoksa
  /// ekler. `bildirim` varsayılan true ile başlar.
  @override
  Future<bool> toggleFavorite(String businessId) => _guard(() async {
    final userId = _userId;
    final deleted = await _client
        .from(_table)
        .delete()
        .eq('user_id', userId)
        .eq('business_id', businessId)
        .select('business_id');
    if (deleted.isNotEmpty) return false;
    try {
      await _client.from(_table).insert({
        'user_id': userId,
        'business_id': businessId,
      });
    } on PostgrestException catch (e) {
      if (e.code != _duplicateKey) rethrow; // Zaten favoride: sorun yok.
    }
    return true;
  });

  @override
  Future<void> setNotify(String businessId, bool notify) => _guard(() async {
    await _client
        .from(_table)
        .update({'bildirim': notify})
        .eq('user_id', _userId)
        .eq('business_id', businessId);
  });

  @override
  Future<bool> getNotify(String businessId) => _guard(() async {
    final row = await _client
        .from(_table)
        .select('bildirim')
        .eq('user_id', _userId)
        .eq('business_id', businessId)
        .maybeSingle();
    return row != null && ((row['bildirim'] as bool?) ?? true);
  });
}
