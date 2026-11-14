import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../constants/map_constants.dart';

/// Harita karolarını göster. Testlerde ağ isteği olmasın diye kapatılır.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

/// Stadia Maps anahtarı (testlerde ezilir). Boşsa karo yüklenmez.
final stadiaApiKeyProvider = Provider<String>((ref) => AppConfig.stadiaApiKey);

/// Stadia karo URL'si; anahtar sorgu parametresine yazılır.
String stadiaTileUrl(String apiKey) => MapConstants.stadiaTileUrl.replaceFirst(
  '{api_key}',
  Uri.encodeQueryComponent(apiKey),
);

/// Önbellek anahtarı: URL'den `api_key` çıkarılır (anahtar değişince karolar
/// yeniden indirilmesin) ve dosya adı olarak güvenli bir kimliğe çevrilir.
String tileCacheKey(String url) {
  final uri = Uri.parse(url);
  final params = Map<String, String>.of(uri.queryParameters)..remove('api_key');
  final clean = Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
    queryParameters: params.isEmpty ? null : params,
  );
  return BuiltInMapCachingProvider.uuidTileKeyGenerator(clean.toString());
}

/// Stadia karo katmanı. [mapTilesEnabledProvider] kapalıysa ya da anahtar
/// boşsa katman hiç kurulmaz (OpenStreetMap'e GERİ DÖNÜLMEZ); harita ve
/// iğneler yine çalışır.
class AppTileLayer extends ConsumerStatefulWidget {
  const AppTileLayer({super.key});

  @override
  ConsumerState<AppTileLayer> createState() => _AppTileLayerState();
}

class _AppTileLayerState extends ConsumerState<AppTileLayer> {
  static bool _warned = false;
  TileProvider? _provider;

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(mapTilesEnabledProvider)) return const SizedBox.shrink();
    final key = ref.watch(stadiaApiKeyProvider);
    if (key.isEmpty) {
      if (kDebugMode && !_warned) {
        _warned = true;
        debugPrint(
          'STADIA_API_KEY boş: harita karoları yüklenmeyecek. '
          '--dart-define-from-file=env/dev.json ile anahtar ver.',
        );
      }
      return const SizedBox.shrink();
    }
    return TileLayer(
      urlTemplate: stadiaTileUrl(key),
      userAgentPackageName: MapConstants.userAgentPackageName,
      maxNativeZoom: MapConstants.maxNativeZoom,
      tileProvider: _provider ??= NetworkTileProvider(
        cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
          maxCacheSize: MapConstants.tileCacheMaxBytes,
          tileKeyGenerator: tileCacheKey,
        ),
      ),
    );
  }
}
