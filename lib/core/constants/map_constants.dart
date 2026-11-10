/// OpenStreetMap karo sunucusu ayarları.
///
/// OSM kullanım kuralları (https://operations.osmfoundation.org/policies/tiles/):
/// istekte uygulamayı tanıtan User-Agent gönderilir ve haritada atıf
/// gösterilir. Kullanım artarsa ücretli bir karo sağlayıcısına geçilmeli.
abstract final class MapConstants {
  static const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// User-Agent için uygulama kimliği (Android applicationId).
  static const userAgentPackageName = 'com.example.gida_app';

  static const copyrightUrl = 'https://www.openstreetmap.org/copyright';

  static const defaultZoom = 14.5;
}
