import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/map/app_tile_layer.dart';
import 'package:gida_app/core/map/map_attribution.dart';
import 'package:latlong2/latlong.dart';

Widget _map({required bool tiles, String? key}) => ProviderScope(
  overrides: [
    mapTilesEnabledProvider.overrideWithValue(tiles),
    if (key != null) stadiaApiKeyProvider.overrideWithValue(key),
  ],
  child: MaterialApp(
    home: Scaffold(
      body: FlutterMap(
        options: const MapOptions(
          initialCenter: LatLng(40.99, 29.03),
          initialZoom: 14,
        ),
        children: const [
          AppTileLayer(),
          Align(alignment: Alignment.bottomLeft, child: MapAttribution()),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('kaynak gösterimi görünür ve dokunma alanı >= 44px', (t) async {
    await t.pumpWidget(_map(tiles: false));
    for (final s in ['© Stadia Maps', '© OpenMapTiles', '© OpenStreetMap']) {
      expect(find.text(s), findsOneWidget);
      final box = t.getSize(
        find
            .ancestor(of: find.text(s), matching: find.byType(ConstrainedBox))
            .first,
      );
      expect(box.height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('anahtarsızken harita hatasız açılır, karo katmanı yok', (
    t,
  ) async {
    await t.pumpWidget(_map(tiles: true, key: ''));
    expect(t.takeException(), isNull);
    expect(find.byType(TileLayer), findsNothing);
    expect(find.text('© Stadia Maps'), findsOneWidget);
  });

  testWidgets('tiles kapalıyken anahtar olsa da karo katmanı yok', (t) async {
    await t.pumpWidget(_map(tiles: false, key: 'abc'));
    expect(find.byType(TileLayer), findsNothing);
  });
}
