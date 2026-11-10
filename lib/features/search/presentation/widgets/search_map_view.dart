import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/map_constants.dart';
import '../../../../core/location/location_providers.dart';
import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/geo.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/widgets/circle_icon_button.dart';
import '../providers/search_providers.dart';
import 'map_bag_card.dart';
import 'osm_attribution.dart';
import 'price_marker.dart';
import 'user_location_dot.dart';

/// Arama sonuçlarının harita görünümü (flutter_map + OpenStreetMap).
class SearchMapView extends ConsumerStatefulWidget {
  const SearchMapView({super.key, required this.bags});

  final List<Bag> bags;

  @override
  ConsumerState<SearchMapView> createState() => _SearchMapViewState();
}

class _SearchMapViewState extends ConsumerState<SearchMapView> {
  final _mapController = MapController();
  String? _selectedId;

  static LatLng _latLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);

  Bag? get _selected {
    for (final bag in widget.bags) {
      if (bag.id == _selectedId) return bag;
    }
    return null; // Filtre değişince seçili paket listeden çıkmış olabilir.
  }

  Future<void> _goToMyLocation() async {
    // Cihaz konumu alınırsa "Mevcut konumum"a geçilir; alınamazsa seçili
    // konum (semt veya Moda) korunur ve harita oraya döner.
    final device = await ref.read(deviceLocationProvider.notifier).refresh();
    if (!mounted) return;
    if (device != null) {
      ref.read(locationPreferenceProvider.notifier).useCurrentLocation();
    }
    final location = ref.read(activeLocationProvider);
    _mapController.move(_latLng(location), MapConstants.defaultZoom);
  }

  /// Aynı konumdaki paketler (aynı işletme) üst üste binmesin diye yan yana
  /// yayılır: n paketten k'ıncısının yatay kayması, işaretçi genişliği
  /// cinsinden.
  static Map<String, double> _spread(List<Bag> bags) {
    final byLocation = <GeoPoint, List<Bag>>{};
    for (final bag in bags) {
      byLocation.putIfAbsent(bag.location, () => []).add(bag);
    }
    return {
      for (final group in byLocation.values)
        for (final (index, bag) in group.indexed)
          bag.id: index - (group.length - 1) / 2,
    };
  }

  Marker _bagMarker(Bag bag, double shift) {
    final selected = bag.id == _selectedId;
    final size = selected ? PriceMarker.selectedSize : PriceMarker.size;
    return Marker(
      point: _latLng(bag.location),
      width: size.width,
      height: size.height,
      // Alignment.x = 2 → bir işaretçi genişliği sağa.
      alignment: Alignment(shift * 2.1, 0),
      child: PriceMarker(
        price: bag.price,
        selected: selected,
        semanticLabel: bag.businessName,
        onTap: () => setState(() => _selectedId = bag.id),
      ),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userLocation = ref.watch(activeLocationProvider);
    final showTiles = ref.watch(mapTilesEnabledProvider);
    final selected = _selected;
    final shifts = _spread(widget.bags);
    // Seçili işaretçi diğerlerinin üstünde çizilsin.
    final ordered = [
      for (final bag in widget.bags)
        if (bag.id != _selectedId) bag,
      ?selected,
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _latLng(userLocation),
            initialZoom: MapConstants.defaultZoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onTap: (_, _) => setState(() => _selectedId = null),
          ),
          children: [
            if (showTiles)
              TileLayer(
                urlTemplate: MapConstants.tileUrl,
                userAgentPackageName: MapConstants.userAgentPackageName,
              ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _latLng(userLocation),
                  width: UserLocationDot.size,
                  height: UserLocationDot.size,
                  child: const UserLocationDot(),
                ),
                for (final bag in ordered) _bagMarker(bag, shifts[bag.id]!),
              ],
            ),
          ],
        ),
        Positioned(
          top: 12,
          right: 16,
          child: CircleIconButton(
            icon: Icons.my_location,
            tooltip: 'Konumuma git',
            onPressed: _goToMyLocation,
          ),
        ),
        const Positioned(left: 0, bottom: 0, child: OsmAttribution()),
        if (selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 28,
            child: MapBagCard(
              bag: selected,
              distanceKm: ref.watch(distanceKmProvider(selected.location)),
              onTap: () => context.push(AppRoutes.bag(selected.id)),
            ),
          ),
      ],
    );
  }
}
