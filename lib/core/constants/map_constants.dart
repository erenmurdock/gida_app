/// Harita karo sağlayıcısı (Stadia Maps) ayarları. URL, stil, kimlik ve
/// önbellek sınırı yalnızca burada durur.
abstract final class MapConstants {
  /// Stadia karo stili (Retina karolar `{r}` ile istenir).
  static const stadiaStyle = 'alidade_smooth';

  /// `{r}`: flutter_map ekran yoğunluğuna göre `@2x` ya da boş koyar.
  /// `{api_key}` TileLayer.additionalOptions'tan dolar.
  static const stadiaTileUrl =
      'https://tiles.stadiamaps.com/tiles/$stadiaStyle/{z}/{x}/{y}{r}.png'
      '?api_key={api_key}';

  /// Stadia'nın desteklediği en yüksek yakınlaştırma.
  static const maxNativeZoom = 20;

  /// User-Agent için uygulama kimliği. Android applicationId ile aynı tutulur;
  /// uygulama kimliği değişince BURASI da güncellenir (iOS bundle id farklı:
  /// com.example.gidaApp).
  static const userAgentPackageName = 'com.example.gida_app';

  /// Cihazdaki karo önbelleğinin en fazla boyutu (bayt): 100 MB.
  static const tileCacheMaxBytes = 100 * 1024 * 1024;

  // Kaynak gösterimi (Stadia: © Stadia Maps © OpenMapTiles © OpenStreetMap).
  static const stadiaAttributionUrl = 'https://stadiamaps.com/attribution/';
  static const openMapTilesUrl = 'https://openmaptiles.org/';
  static const copyrightUrl = 'https://www.openstreetmap.org/copyright';

  static const defaultZoom = 14.5;
}
