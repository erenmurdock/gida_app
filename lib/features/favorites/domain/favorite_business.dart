import '../../bag/domain/bag.dart';
import '../../business/domain/business.dart';

/// Favoriler ekranındaki bir işletme ve bugünkü paket durumu.
class FavoriteBusiness {
  const FavoriteBusiness({
    required this.business,
    required this.todayBags,
    required this.distanceKm,
    required this.notify,
  });

  final Business business;

  /// İşletmenin bugün rezervasyonu açık paketleri (tükenenler dahil).
  final List<Bag> todayBags;
  final double distanceKm;

  /// "Paket çıkınca bildirim gelsin" açık mı.
  final bool notify;

  /// Satın alınabilir paketler, en yakın teslim saati önce.
  List<Bag> get availableBags =>
      todayBags.where((bag) => !bag.isSoldOut).toList()
        ..sort((a, b) => a.pickupStart.compareTo(b.pickupStart));

  bool get hasBagsToday => todayBags.isNotEmpty;

  /// Bugün paketi vardı ama hepsi satıldı.
  bool get isSoldOut => hasBagsToday && availableBags.isEmpty;

  /// Kartta gösterilen ve dokununca açılan paket.
  Bag? get nextBag {
    final available = availableBags;
    return available.isEmpty ? null : available.first;
  }

  /// Bugün kalan toplam paket adedi.
  int get remainingCount =>
      todayBags.fold(0, (sum, bag) => sum + bag.remainingCount);

  /// Sıralama: paketi olanlar (en yakın teslim saati önce), sonra tükenenler,
  /// en altta bugün paketi olmayanlar (ada göre).
  static List<FavoriteBusiness> sorted(Iterable<FavoriteBusiness> items) {
    int group(FavoriteBusiness item) => item.nextBag != null
        ? 0
        : item.isSoldOut
        ? 1
        : 2;

    DateTime? firstStart(FavoriteBusiness item) =>
        (item.nextBag ?? item.todayBags.firstOrNull)?.pickupStart;

    return [...items]..sort((a, b) {
      final byGroup = group(a).compareTo(group(b));
      if (byGroup != 0) return byGroup;
      final aStart = firstStart(a);
      final bStart = firstStart(b);
      if (aStart != null && bStart != null && aStart != bStart) {
        return aStart.compareTo(bStart);
      }
      return a.business.name.compareTo(b.business.name);
    });
  }
}
