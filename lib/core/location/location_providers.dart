import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/geo.dart';
import 'location_service.dart';

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);

/// Cihazın konumu (geolocator). Henüz alınamadıysa, izin verilmediyse veya
/// konum servisi kapalıysa `null`.
///
/// Mesafe hesaplarında doğrudan kullanılmaz; kullanıcının seçtiği konumu
/// ("Mevcut konumum" veya bir semt) veren `activeLocationProvider`
/// (`features/profile`) kullanılır. O provider bunu yalnızca "Mevcut konumum"
/// seçiliyken okur; böylece semt seçen kullanıcıdan konum izni istenmez.
final deviceLocationProvider = NotifierProvider<DeviceLocation, GeoPoint?>(
  DeviceLocation.new,
);

class DeviceLocation extends Notifier<GeoPoint?> {
  @override
  GeoPoint? build() {
    _locate();
    return null;
  }

  Future<GeoPoint?> _locate() async {
    final location = await ref.read(locationServiceProvider).currentLocation();
    if (location != null && ref.mounted) state = location;
    return ref.mounted ? state : location;
  }

  /// Konumu yeniden ister; alınamazsa bilinen son konumu (o da yoksa `null`)
  /// döndürür.
  Future<GeoPoint?> refresh() => _locate();
}
