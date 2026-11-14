import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/domain/bag_category.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../../domain/bag_search.dart';
import '../../domain/search_filters.dart';
import '../widgets/view_mode_toggle.dart';

/// Ara sekmesinin tek durum nesnesi.
final searchFiltersProvider =
    NotifierProvider<SearchFiltersNotifier, SearchFilters>(
      SearchFiltersNotifier.new,
    );

/// Ara sonuç görünümü (liste/harita). Keşfet "Tümünü gör" listeyi zorlar.
final searchViewModeProvider = StateProvider<SearchViewMode>(
  (ref) => SearchViewMode.list,
);

/// Filtre yokken de sonuç listesini göster (başlangıç kategori ızgarası yerine).
/// Keşfet "Tümünü gör" açar; filtreleri temizlemek kapatır.
final searchBrowseAllProvider = StateProvider<bool>((ref) => false);

class SearchFiltersNotifier extends Notifier<SearchFilters> {
  @override
  SearchFilters build() => const SearchFilters();

  void setQuery(String query) => state = state.copyWith(query: query);

  /// Filtre panelinden "X paketi göster".
  void apply(SearchFilters filters) => state = filters;

  /// "Ne arıyorsun?" kutusu: yalnızca bu kategori.
  void selectCategory(BagCategory category) =>
      state = state.copyWith(categories: {category});

  void toggleAvailableNow() =>
      state = state.copyWith(availableNow: !state.availableNow);

  void toggleQuickDistance() => state = state.copyWith(
    maxDistanceKm: () =>
        state.isWithinQuickDistance ? null : SearchFilters.quickDistanceKm,
  );

  void toggleQuickPrice() => state = state.copyWith(
    maxPrice: () =>
        state.isUnderQuickPrice ? null : SearchFilters.quickMaxPrice,
  );

  void toggleTag(String tag) => state = state.copyWith(
    tags: state.tags.contains(tag)
        ? ({...state.tags}..remove(tag))
        : {...state.tags, tag},
  );

  /// "Filtreleri temizle": arama metni dahil her şeyi sıfırlar.
  void clearAll() {
    ref.read(searchBrowseAllProvider.notifier).state = false;
    state = const SearchFilters();
  }
}

/// Verilen filtrelere göre sonuçlar (filtre panelindeki canlı sayı için de).
final searchPreviewProvider = Provider.autoDispose
    .family<AsyncValue<List<Bag>>, SearchFilters>((ref, filters) {
      // Supabase: süzme ve sıralama sunucuda (`search_bags`), istemcide ikinci
      // süzme yok.
      if (ref.watch(isSupabaseModeProvider)) {
        return ref.watch(_serverSearchProvider(filters));
      }
      // Mock: davranış aynen korunur (yakındaki paketler üzerinde istemci
      // süzmesi, dakikada bir yenilenir).
      final now = ref.watch(minuteClockProvider);
      final location = ref.watch(activeLocationProvider);
      return ref
          .watch(nearbyBagsProvider)
          .whenData(
            (bags) => searchBags(bags, filters, now: now, location: location),
          );
    });

/// Sunucu araması. Dakika saatini İZLEMEZ (her dakika ağ isteği + yükleniyor
/// titremesi olmasın); sonuçlar filtre, konum ve gün değişince ya da ekran
/// yenilenince güncellenir. Sunucu kendi saatiyle yalnızca rezerve
/// edilebilenleri döndürür.
final _serverSearchProvider = FutureProvider.autoDispose
    .family<List<Bag>, SearchFilters>((ref, filters) {
      ref.watch(currentDayProvider);
      final location = ref.watch(activeLocationProvider);
      return ref
          .watch(bagRepositoryProvider)
          .searchBags(
            filters,
            location: location,
            now: ref.read(clockProvider)(),
          );
    });

/// Uygulanmış filtrelere göre arama sonuçları.
final searchResultsProvider = Provider<AsyncValue<List<Bag>>>(
  (ref) => ref.watch(searchPreviewProvider(ref.watch(searchFiltersProvider))),
);
