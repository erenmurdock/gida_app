import '../../../core/utils/geo.dart';
import '../../../core/utils/turkish_text.dart';
import '../../bag/domain/bag.dart';
import 'search_filters.dart';

/// Arama ve filtreleme; yan etkisiz, test edilebilir.
///
/// Yalnızca şu an rezerve edilebilen paketler (tükenmemiş ve rezervasyonu
/// açık) döner. Supabase'e geçişte metin araması ve mesafe süzmesi RPC'ye
/// taşınabilir; bu fonksiyon istemcide kalan süzme için kullanılır.
List<Bag> searchBags(
  Iterable<Bag> bags,
  SearchFilters filters, {
  required DateTime now,
  required GeoPoint location,
}) {
  final words = TurkishText.words(filters.query);
  final distances = <String, double>{
    for (final bag in bags) bag.id: location.distanceKmTo(bag.location),
  };

  final results = bags.where((bag) {
    if (!bag.canReserve(now)) return false;
    if (!matchesQuery(bag, words)) return false;
    if (filters.categories.isNotEmpty &&
        !filters.categories.contains(bag.category)) {
      return false;
    }
    if (filters.maxPrice case final max? when bag.price > max) return false;
    if (filters.maxDistanceKm case final max? when distances[bag.id]! > max) {
      return false;
    }
    if (filters.availableNow && !isPickupOpen(bag, now)) return false;
    if (!filters.tags.every(bag.tags.contains)) return false;
    return true;
  }).toList();

  int byDistance(Bag a, Bag b) => distances[a.id]!.compareTo(distances[b.id]!);
  results.sort(
    (a, b) => switch (filters.sort) {
      SearchSort.distance => byDistance(a, b),
      SearchSort.price => _then(a.price.compareTo(b.price), byDistance(a, b)),
      SearchSort.pickupTime => _then(
        a.pickupStart.compareTo(b.pickupStart),
        byDistance(a, b),
      ),
    },
  );
  return results;
}

int _then(int first, int second) => first != 0 ? first : second;

/// Her kelime işletme adında, açıklamada veya kategori adında geçmeli.
/// [words] `TurkishText.words` ile katlanmış olmalı; boşsa her paket eşleşir.
bool matchesQuery(Bag bag, List<String> words) => words.every(
  (word) =>
      TurkishText.containsWord(bag.businessName, word) ||
      TurkishText.containsWord(bag.description, word) ||
      TurkishText.containsWord(bag.category.label, word),
);

/// Teslim başlamış ve henüz bitmemiş ("Şimdi alınabilir").
bool isPickupOpen(Bag bag, DateTime now) =>
    !now.isBefore(bag.pickupStart) && now.isBefore(bag.pickupEnd);
