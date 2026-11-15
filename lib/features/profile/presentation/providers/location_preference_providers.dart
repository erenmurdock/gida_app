import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/location/location_providers.dart';
import '../../../../core/utils/geo.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/location_preference_store.dart';
import '../../domain/location_preference.dart';

/// Cihazdaki kalıcı depo; `main` gerçek `SharedPreferences` ile ezer. Yoksa
/// (testler, yükleme hatası) tercih yalnızca bellekte tutulur.
final locationPreferenceStoreProvider = Provider<LocationPreferenceStore?>(
  (ref) => null,
);

/// Kullanıcının seçtiği konum: "Mevcut konumum" (varsayılan) veya bir semt.
/// Cihazda kalıcıdır (yalnızca tür + semt kimliği; KVKK: koordinat saklanmaz,
/// sunucuya gönderilmez). Çıkışta ve hesap silinince silinir.
final locationPreferenceProvider =
    NotifierProvider<LocationPreferenceNotifier, LocationPreference>(
      LocationPreferenceNotifier.new,
    );

class LocationPreferenceNotifier extends Notifier<LocationPreference> {
  LocationPreferenceStore? get _store =>
      ref.read(locationPreferenceStoreProvider);

  @override
  LocationPreference build() {
    // Oturum kapanınca (çıkış, hesap silme) cihazı başkası kullanabilir:
    // tercih silinir, varsayılana dönülür.
    ref.listen(authUserProvider, (previous, next) {
      if (previous != null && next == null) reset();
    });
    return _store?.read() ?? const LocationPreference.currentLocation();
  }

  void selectDistrict(District district) {
    state = LocationPreference.district(district);
    _store?.save(state);
  }

  /// Kayıtlı tercihi siler ve "Mevcut konumum"a döner.
  void reset() {
    state = const LocationPreference.currentLocation();
    _store?.clear();
  }

  /// "Mevcut konumumu kullan": cihaz konumu yeniden istenir.
  Future<void> useCurrentLocation() async {
    state = const LocationPreference.currentLocation();
    _store?.save(state);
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
