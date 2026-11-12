import 'favorites_repository.dart';

/// Favorileri bellekte tutar; uygulama kapanınca silinir.
class MockFavoritesRepository implements FavoritesRepository {
  MockFavoritesRepository({
    this.delay = const Duration(milliseconds: 300),
    Set<String> initialFavorites = const {},
  }) : _favorites = {...initialFavorites},
       _notify = {for (final id in initialFavorites) id: true};

  final Duration delay;
  final Set<String> _favorites;

  /// Bildirim tercihi. Favoriden çıkarılınca silinmez; böylece "Geri al" ile
  /// yeniden eklenen işletme eski tercihine döner.
  final Map<String, bool> _notify;

  @override
  Future<Set<String>> getFavoriteBusinessIds() async {
    await Future<void>.delayed(delay);
    return {..._favorites};
  }

  @override
  Future<Map<String, bool>> getFavorites() async {
    await Future<void>.delayed(delay);
    return {for (final id in _favorites) id: _notify[id] ?? true};
  }

  @override
  Future<bool> toggleFavorite(String businessId) async {
    await Future<void>.delayed(delay);
    if (_favorites.remove(businessId)) return false;
    _favorites.add(businessId);
    _notify.putIfAbsent(businessId, () => true);
    return true;
  }

  @override
  Future<void> setNotify(String businessId, bool notify) async {
    await Future<void>.delayed(delay);
    if (_favorites.contains(businessId)) _notify[businessId] = notify;
  }

  @override
  Future<bool> getNotify(String businessId) async {
    await Future<void>.delayed(delay);
    return _favorites.contains(businessId) && (_notify[businessId] ?? true);
  }
}
