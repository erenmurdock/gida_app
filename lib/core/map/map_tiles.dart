import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/map_constants.dart';

/// Harita karolarını göster. Testlerde ağ isteği olmasın diye kapatılır.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);

/// OpenStreetMap karo katmanı; [mapTilesEnabledProvider] kapalıysa boş.
class OsmTileLayer extends ConsumerWidget {
  const OsmTileLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(mapTilesEnabledProvider)) return const SizedBox.shrink();
    return TileLayer(
      urlTemplate: MapConstants.tileUrl,
      userAgentPackageName: MapConstants.userAgentPackageName,
    );
  }
}
