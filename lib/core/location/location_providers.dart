import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/geo.dart';
import 'location_service.dart';

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);

/// Kullanıcının konumu. [GeoPoint.moda] ile başlar; cihaz konumu gelirse
/// güncellenir. İzin verilmezse sessizce varsayılanda kalır.
final userLocationProvider = NotifierProvider<UserLocation, GeoPoint>(
  UserLocation.new,
);

class UserLocation extends Notifier<GeoPoint> {
  @override
  GeoPoint build() {
    _locate();
    return GeoPoint.moda;
  }

  Future<void> _locate() async {
    final location = await ref.read(locationServiceProvider).currentLocation();
    if (location != null && ref.mounted) state = location;
  }

  /// "Konumuma git": konumu yeniden ister, güncel konumu döndürür.
  Future<GeoPoint> refresh() async {
    await _locate();
    return state;
  }
}

/// Kullanıcının konumundan bir noktaya mesafe, km.
final distanceKmProvider = Provider.family<double, GeoPoint>(
  (ref, point) => ref.watch(userLocationProvider).distanceKmTo(point),
);
