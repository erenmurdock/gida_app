import '../../bag/domain/bag.dart';
import '../../bag/domain/bag_category.dart';

/// Arama sonuçlarının sıralaması.
enum SearchSort {
  distance('Yakınlık'),
  price('Fiyat'),
  pickupTime('Teslim saati');

  const SearchSort(this.label);

  final String label;
}

/// Ara sekmesinin tüm durumu: arama metni, filtreler ve sıralama.
class SearchFilters {
  const SearchFilters({
    this.query = '',
    this.categories = const {},
    this.maxPrice,
    this.maxDistanceKm,
    this.availableNow = false,
    this.tags = const {},
    this.sort = SearchSort.distance,
  });

  /// Fiyat kaydırıcısı aralığı (₺). En üst değer "sınırsız" demektir.
  static const minPriceLimit = 50.0;
  static const maxPriceLimit = 300.0;

  /// Mesafe kaydırıcısı aralığı (km). En üst değer "sınırsız" demektir.
  static const minDistanceLimit = 0.5;
  static const maxDistanceLimit = 10.0;

  /// Hızlı çiplerin değerleri: "2 km içinde", "100 ₺ altı".
  static const quickDistanceKm = 2.0;
  static const quickMaxPrice = 100.0;

  final String query;
  final Set<BagCategory> categories;

  /// En yüksek fiyat (dahil); `null` = sınırsız.
  final double? maxPrice;

  /// En fazla mesafe (dahil); `null` = sınırsız.
  final double? maxDistanceKm;

  /// Teslim penceresi şu an açık olanlar.
  final bool availableNow;

  /// Paket bu etiketlerin hepsine sahip olmalı ([BagTags]).
  final Set<String> tags;
  final SearchSort sort;

  bool get hasQuery => query.trim().isNotEmpty;

  /// Filtreler butonundaki rozet: her kategori ve etiket ayrı sayılır;
  /// arama metni ve sıralama sayılmaz.
  int get activeCount =>
      categories.length +
      tags.length +
      (maxPrice != null ? 1 : 0) +
      (maxDistanceKm != null ? 1 : 0) +
      (availableNow ? 1 : 0);

  /// Arama boş ve filtre yok: başlangıç ekranı gösterilir.
  bool get isEmpty => !hasQuery && activeCount == 0;

  bool get isWithinQuickDistance => maxDistanceKm == quickDistanceKm;
  bool get isUnderQuickPrice => maxPrice == quickMaxPrice;

  SearchFilters copyWith({
    String? query,
    Set<BagCategory>? categories,
    double? Function()? maxPrice,
    double? Function()? maxDistanceKm,
    bool? availableNow,
    Set<String>? tags,
    SearchSort? sort,
  }) => SearchFilters(
    query: query ?? this.query,
    categories: categories ?? this.categories,
    maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
    maxDistanceKm: maxDistanceKm != null ? maxDistanceKm() : this.maxDistanceKm,
    availableNow: availableNow ?? this.availableNow,
    tags: tags ?? this.tags,
    sort: sort ?? this.sort,
  );

  /// Filtreleri ve sıralamayı sıfırlar, arama metnini korur.
  SearchFilters withoutFilters() => SearchFilters(query: query);

  @override
  bool operator ==(Object other) =>
      other is SearchFilters &&
      other.query == query &&
      _sameSet(other.categories, categories) &&
      other.maxPrice == maxPrice &&
      other.maxDistanceKm == maxDistanceKm &&
      other.availableNow == availableNow &&
      _sameSet(other.tags, tags) &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(
    query,
    Object.hashAllUnordered(categories),
    maxPrice,
    maxDistanceKm,
    availableNow,
    Object.hashAllUnordered(tags),
    sort,
  );

  static bool _sameSet<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);
}
