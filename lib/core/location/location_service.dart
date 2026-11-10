import 'package:geolocator/geolocator.dart';

import '../utils/geo.dart';

/// Cihaz konumu. Testlerde sahte bir uygulama ile değiştirilir.
abstract interface class LocationService {
  /// Konum izni ister ve anlık konumu döndürür. İzin verilmezse, konum
  /// servisi kapalıysa veya konum alınamazsa `null` (hata fırlatmaz).
  Future<GeoPoint?> currentLocation();
}

/// geolocator ile çalışan uygulama.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService({
    this.timeLimit = const Duration(seconds: 10),
  });

  final Duration timeLimit;

  @override
  Future<GeoPoint?> currentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          permission == LocationPermission.unableToDetermine) {
        return null;
      }

      // KVKK: yalnızca mesafe için yaklaşık konum yeterli; kaydedilmez.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: timeLimit,
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Object {
      // Emülatörde konum yok, eklenti yok (testler), zaman aşımı vb.
      return null;
    }
  }
}
