import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/location/location_providers.dart';
import '../../../../core/utils/geo.dart';
import '../../domain/location_preference.dart';

/// Kullanıcının seçtiği konum: "Mevcut konumum" (varsayılan) veya bir semt.
/// Şimdilik yalnızca bellekte; Supabase'e geçişte cihazda saklanabilir
/// (KVKK: sunucuya gönderilmesi gerekmez).
final locationPreferenceProvider =
    NotifierProvider<LocationPreferenceNotifier, LocationPreference>(
      LocationPreferenceNotifier.new,
    );

class LocationPreferenceNotifier extends Notifier<LocationPreference> {
  @override
  LocationPreference build() => const LocationPreference.currentLocation();

  void selectDistrict(District district) =>
      state = LocationPreference.district(district);

  /// "Mevcut konumumu kullan": cihaz konumu yeniden istenir.
  Future<void> useCurrentLocation() async {
    state = const LocationPreference.currentLocation();
    await ref.read(deviceLocationProvider.notifier).refresh();
  }
}

/// Mesafe hesaplarının ve haritanın merkezi (Keşfet, Ara, Favoriler, detay).
/// Semt seçiliyse onun koordinatı; değilse cihaz konumu, o da yoksa Moda.
final activeLocationProvider = Provider<GeoPoint>((ref) {
  final district = ref.watch(locationPreferenceProvider).district;
  if (district != null) return district.location;
  return ref.watch(deviceLocationProvider) ?? District.moda.location;
});

/// Keşfet başlığında ve Profil'de gösterilen konum adı.
final locationLabelProvider = Provider<String>((ref) {
  final district = ref.watch(locationPreferenceProvider).district;
  if (district != null) return district.label;
  // Cihaz konumu alınamadıysa Moda kullanılıyor; adı da onu söylesin.
  return ref.watch(deviceLocationProvider) == null
      ? District.moda.label
      : currentLocationLabel;
});

const currentLocationLabel = 'Mevcut konumun';

/// Seçili konumdan bir noktaya mesafe, km.
final distanceKmProvider = Provider.family<double, GeoPoint>(
  (ref, point) => ref.watch(activeLocationProvider).distanceKmTo(point),
);
