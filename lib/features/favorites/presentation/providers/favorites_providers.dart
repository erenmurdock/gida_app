import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../business/presentation/providers/business_providers.dart';
import '../../data/favorites_repository.dart';
import '../../data/mock_favorites_repository.dart';
import '../../domain/favorite_business.dart';

/// Favori verisinin kaynağı. Supabase'e geçişte yalnızca burası değişir.
final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => MockFavoritesRepository(),
);

/// Favori işletmeler: işletme id → "paket çıkınca haber ver" açık mı.
/// Kalp butonları anında tepki versin diye değişiklikler önce burada yapılır,
/// sonra repository'ye yazılır; hata olursa geri alınır.
final favoritesProvider =
    AsyncNotifierProvider<FavoritesNotifier, Map<String, bool>>(
      FavoritesNotifier.new,
    );

class FavoritesNotifier extends AsyncNotifier<Map<String, bool>> {
  FavoritesRepository get _repository => ref.read(favoritesRepositoryProvider);

  @override
  Future<Map<String, bool>> build() async {
    final repository = ref.watch(favoritesRepositoryProvider);
    final ids = await repository.getFavoriteBusinessIds();
    final notify = await Future.wait(ids.map(repository.getNotify));
    return Map.fromIterables(ids, notify);
  }

  Map<String, bool> get _current => state.value ?? const {};

  bool isFavorite(String businessId) => _current.containsKey(businessId);

  Future<void> toggle(String businessId) =>
      setFavorite(businessId, !isFavorite(businessId));

  /// İşletmeyi favorilere ekler (`true`) veya çıkarır (`false`).
  Future<void> setFavorite(String businessId, bool favorite) async {
    if (isFavorite(businessId) == favorite) return;
    final before = _current;
    state = AsyncData(
      favorite
          ? {...before, businessId: true}
          : ({...before}..remove(businessId)),
    );
    try {
      final nowFavorite = await _repository.toggleFavorite(businessId);
      if (nowFavorite && isFavorite(businessId)) {
        // Geri alınan işletme eski bildirim tercihine döner.
        final notify = await _repository.getNotify(businessId);
        if (isFavorite(businessId)) {
          state = AsyncData({..._current, businessId: notify});
        }
      }
    } on Exception {
      state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> setNotify(String businessId, bool notify) async {
    if (!isFavorite(businessId)) return;
    final before = _current;
    state = AsyncData({...before, businessId: notify});
    try {
      await _repository.setNotify(businessId, notify);
    } on Exception {
      state = AsyncData(before);
      rethrow;
    }
  }
}

/// İşletme favoride mi (Keşfet kartı, detay ve Favoriler'deki kalpler).
final isFavoriteBusinessProvider = Provider.family<bool, String>(
  (ref, businessId) => ref.watch(
    favoritesProvider.select((s) => s.value?.containsKey(businessId) ?? false),
  ),
);

/// Favoriler ekranı listesi, sıralı. İşletmeler ve paketler önbellekten
/// geldiği için kalp/geri al anında yansır.
final favoriteBusinessesProvider = Provider<AsyncValue<List<FavoriteBusiness>>>(
  (ref) {
    final favorites = ref.watch(favoritesProvider);
    final bags = ref.watch(nearbyBagsProvider);
    final now = ref.watch(minuteClockProvider);
    final location = ref.watch(activeLocationProvider);

    final notifyById = favorites.value;
    if (notifyById == null) return _pending(favorites);
    if (notifyById.isEmpty) return const AsyncData([]);
    final allBags = bags.value;
    if (allBags == null) return _pending(bags);

    final items = <FavoriteBusiness>[];
    for (final MapEntry(key: id, value: notify) in notifyById.entries) {
      final business = ref.watch(businessByIdProvider(id));
      final value = business.value;
      if (value == null) {
        if (business.isLoading || business.hasError) {
          return _pending(business);
        }
        continue; // İşletme artık yok.
      }
      items.add(
        FavoriteBusiness(
          business: value,
          todayBags: [
            for (final bag in allBags)
              if (bag.businessId == id && _isBookableToday(bag, now)) bag,
          ],
          distanceKm: location.distanceKmTo(value.location),
          notify: notify,
        ),
      );
    }
    return AsyncData(FavoriteBusiness.sorted(items));
  },
);

/// Bugünkü ve rezervasyonu hâlâ açık (tükenmiş olabilir).
bool _isBookableToday(Bag bag, DateTime now) =>
    bag.pickupStart.year == now.year &&
    bag.pickupStart.month == now.month &&
    bag.pickupStart.day == now.day &&
    bag.isReservationOpen(now);

/// Yükleniyor ya da hata durumunu liste türüne taşır.
AsyncValue<List<FavoriteBusiness>> _pending(AsyncValue<Object?> value) =>
    value.hasError
    ? AsyncError(value.error!, value.stackTrace ?? StackTrace.current)
    : const AsyncLoading();
