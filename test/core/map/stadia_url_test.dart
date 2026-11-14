import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/constants/map_constants.dart';
import 'package:gida_app/core/map/app_tile_layer.dart';

void main() {
  test('anahtarlı URL: alidade_smooth, {r} ve api_key', () {
    final url = stadiaTileUrl('abc123');
    expect(
      url,
      'https://tiles.stadiamaps.com/tiles/alidade_smooth/{z}/{x}/{y}{r}.png'
      '?api_key=abc123',
    );
    expect(url, isNot(contains('openstreetmap')));
  });

  test('anahtar URL için kodlanır', () {
    expect(stadiaTileUrl('a b&c'), contains('api_key=a+b%26c'));
  });

  test('anahtarsız (boş) anahtar URL\'ye boş geçer, OSM adresi yok', () {
    final url = stadiaTileUrl('');
    expect(url, endsWith('?api_key='));
    expect(url, startsWith('https://tiles.stadiamaps.com/'));
  });

  test('önbellek anahtarı api_key\'e bağlı değildir', () {
    const base =
        'https://tiles.stadiamaps.com/tiles/alidade_smooth/14/9/6@2x.png';
    expect(tileCacheKey('$base?api_key=A'), tileCacheKey('$base?api_key=B'));
    expect(tileCacheKey('$base?api_key=A'), tileCacheKey(base));
    expect(
      tileCacheKey('$base?api_key=A'),
      isNot(tileCacheKey(base.replaceFirst('/9/', '/10/'))),
    );
  });

  test('önbellek sınırı 100 MB', () {
    expect(MapConstants.tileCacheMaxBytes, 100 * 1024 * 1024);
  });
}
