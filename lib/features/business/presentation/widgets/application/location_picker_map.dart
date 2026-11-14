import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../../core/constants/map_constants.dart';
import '../../../../../core/map/app_tile_layer.dart';
import '../../../../../core/map/map_attribution.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/geo.dart';

/// İşletmenin konumunu seçmek için harita: dokunulan yere iğne konur.
class LocationPickerMap extends StatelessWidget {
  const LocationPickerMap({
    super.key,
    required this.location,
    required this.onChanged,
    this.height = 200,
  });

  final GeoPoint location;
  final ValueChanged<GeoPoint> onChanged;
  final double height;

  static const pinSize = 40.0;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(location.latitude, location.longitude);
    return Semantics(
      label: 'İşletme konumu haritası. Konumu değiştirmek için haritaya dokun.',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: MapConstants.defaultZoom + 1,
                  backgroundColor: AppColors.mintLight,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onTap: (_, tapped) =>
                      onChanged(GeoPoint(tapped.latitude, tapped.longitude)),
                ),
                children: [
                  const AppTileLayer(),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: point,
                        width: pinSize,
                        height: pinSize,
                        // İğnenin ucu noktaya denk gelsin.
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on,
                          size: pinSize,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Positioned(left: 0, bottom: 0, child: MapAttribution()),
            ],
          ),
        ),
      ),
    );
  }
}
