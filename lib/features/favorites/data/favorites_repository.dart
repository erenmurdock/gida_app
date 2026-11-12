/// Kullanıcının favori işletmeleri ve "paket çıkınca haber ver" tercihleri.
///
/// Supabase'de `favorites(user_id, business_id, bildirim)` tablosu; RLS ile
/// kullanıcı yalnızca kendi satırlarını görür. Yalnızca
/// `favoritesRepositoryProvider` değiştirilir.
abstract interface class FavoritesRepository {
  Future<Set<String>> getFavoriteBusinessIds();

  /// Tüm favoriler tek seferde: işletme id → bildirim açık mı.
  Future<Map<String, bool>> getFavorites();

  /// Favorideyse çıkarır, değilse ekler. Yeni durumu döndürür (`true` =
  /// favoride). Yeni eklenen işletmede bildirim varsayılan olarak açıktır.
  Future<bool> toggleFavorite(String businessId);

  Future<void> setNotify(String businessId, bool notify);

  /// Favoride değilse `false`.
  Future<bool> getNotify(String businessId);
}
