import '../../../core/utils/geo.dart';

/// Konum sayfasında seçilebilen semt.
class District {
  const District({
    required this.id,
    required this.name,
    required this.label,
    required this.location,
  });

  final String id;

  /// Listede görünen ad: "Moda".
  final String name;

  /// Keşfet başlığında ve Profil'de görünen ad: "Moda, Kadıköy".
  final String label;

  /// Semt merkezinin yaklaşık koordinatı.
  final GeoPoint location;

  /// Seçilebilen semtler (şimdilik mock işletmelerin olduğu Kadıköy).
  /// Gerçek veride il/ilçe/semt listesi ve koordinatlar sunucudan gelir.
  static const all = [moda, kadikoyMerkez, yeldegirmeni, fenerbahce, goztepe];

  static const moda = District(
    id: 'moda',
    name: 'Moda',
    label: 'Moda, Kadıköy',
    location: GeoPoint.moda,
  );
  static const kadikoyMerkez = District(
    id: 'kadikoy-merkez',
    name: 'Kadıköy merkez',
    label: 'Kadıköy merkez',
    location: GeoPoint(40.9905, 29.0275),
  );
  static const yeldegirmeni = District(
    id: 'yeldegirmeni',
    name: 'Yeldeğirmeni',
    label: 'Yeldeğirmeni, Kadıköy',
    location: GeoPoint(40.9958, 29.0306),
  );
  static const fenerbahce = District(
    id: 'fenerbahce',
    name: 'Fenerbahçe',
    label: 'Fenerbahçe, Kadıköy',
    location: GeoPoint(40.9705, 29.0425),
  );
  static const goztepe = District(
    id: 'goztepe',
    name: 'Göztepe',
    label: 'Göztepe, Kadıköy',
    location: GeoPoint(40.9775, 29.0625),
  );
}

/// Mesafelerin hangi konuma göre hesaplanacağı: cihazın konumu ("Mevcut
/// konumum") veya listeden seçilen bir semt.
class LocationPreference {
  /// "Mevcut konumum".
  const LocationPreference.currentLocation() : district = null;

  const LocationPreference.district(District this.district);

  /// Seçilen semt; `null` = mevcut konum.
  final District? district;

  bool get usesCurrentLocation => district == null;

  @override
  bool operator ==(Object other) =>
      other is LocationPreference && other.district?.id == district?.id;

  @override
  int get hashCode => district?.id.hashCode ?? 0;
}
