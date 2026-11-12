import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../../business/presentation/providers/business_providers.dart';
import '../../../../core/supabase/supabase_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../business/domain/business.dart';
import '../../data/favorites_repository.dart';
import '../../data/mock_favorites_repository.dart';
import '../../data/supabase_favorites_repository.dart';
import '../../domain/favorite_business.dart';

/// Favori verisinin kaynağı: `DATA_SOURCE=supabase` iken `favorites` tablosu,
/// yoksa mock. Oturum değişince (çıkış/giriş) yeniden kurulur.
final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  if (!ref.watch(isSupabaseModeProvider)) return MockFavoritesRepository();
  ref.watch(authUserProvider);
  return SupabaseFavoritesRepository(ref.watch(supabaseClientProvider));
});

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
    return ref.watch(favoritesRepositoryProvider).getFavorites();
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

/// Sorgulanacak işletme id'leri, sıralı ve virgülle birleşik ("" = favori
/// yok); favoriler yüklenmediyse `null`. Oturumda görülen id'lerin BİRLEŞİMİdir:
/// favoriden çıkarıp "Geri al" denince ve bildirim anahtarı değişince sorgu
/// yenilenmez (kart anında geri gelir); yalnızca yeni bir işletme favorilenince
/// yenilenir. Depo (oturum) değişince sıfırlanır.
final _favoriteIdsKeyProvider = NotifierProvider<_SeenFavoriteIds, String?>(
  _SeenFavoriteIds.new,
);

class _SeenFavoriteIds extends Notifier<String?> {
  final _seen = <String>{};
  FavoritesRepository? _repository;

  @override
  String? build() {
    final repository = ref.watch(favoritesRepositoryProvider);
    if (!identical(_repository, repository)) {
      _repository = repository;
      _seen.clear();
    }
    final current = ref.watch(favoritesProvider).value;
    if (current == null && _seen.isEmpty) return null;
    if (current != null) _seen.addAll(current.keys);
    return (_seen.toList()..sort()).join(',');
  }
}

Set<String> _idsOf(String key) => key.isEmpty ? {} : key.split(',').toSet();

/// Favori işletmelerin kartları: tek sorgu (`business_listings`, `id in`).
final favoriteBusinessListProvider = FutureProvider<List<Business>>((
  ref,
) async {
  final key = ref.watch(_favoriteIdsKeyProvider);
  if (key == null || key.isEmpty) return const [];
  return ref.watch(businessRepositoryProvider).getBusinessesByIds(_idsOf(key));
});

/// Favori işletmelerin BUGÜNKÜ paketleri (yarıçaptan bağımsız; Supabase'de
/// `bag_listings`, `business_id in` ve `bugun`). `nearbyBagsProvider`'a bağlı
/// DEĞİLDİR.
final favoriteTodayBagsProvider = FutureProvider<List<Bag>>((ref) async {
  ref.watch(currentDayProvider);
  final key = ref.watch(_favoriteIdsKeyProvider);
  if (key == null || key.isEmpty) return const [];
  return ref.watch(bagRepositoryProvider).getTodayBagsOfBusinesses(_idsOf(key));
});

/// Favoriler ekranı listesi, sıralı. Kümeye eklenen işletme gelene kadar
/// (yeniden sorgu sürerken) liste yükleniyor görünür; çıkarılan işletme
/// anında kaybolur.
final favoriteBusinessesProvider = Provider<AsyncValue<List<FavoriteBusiness>>>(
  (ref) {
    final favorites = ref.watch(favoritesProvider);
    final businesses = ref.watch(favoriteBusinessListProvider);
    final bags = ref.watch(favoriteTodayBagsProvider);
    final now = ref.watch(minuteClockProvider);
    final location = ref.watch(activeLocationProvider);

    final notifyById = favorites.value;
    if (notifyById == null) return _pending(favorites);
    if (notifyById.isEmpty) return const AsyncData([]);
    final loadedBusinesses = businesses.value;
    if (loadedBusinesses == null) return _pending(businesses);
    final allBags = bags.value;
    if (allBags == null) return _pending(bags);

    final byId = {for (final b in loadedBusinesses) b.id: b};
    final items = <FavoriteBusiness>[];
    for (final MapEntry(key: id, value: notify) in notifyById.entries) {
      final value = byId[id];
      if (value == null) {
        // Küme yeni değiştiyse işletme henüz gelmemiştir; değilse artık yok.
        if (businesses.isLoading) return const AsyncLoading();
        continue;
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
