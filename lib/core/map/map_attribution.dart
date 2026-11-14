import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/map_constants.dart';
import '../theme/app_colors.dart';

/// Harita köşesinde HER ZAMAN görünen kaynak gösterimi (Stadia Maps şartı):
/// © Stadia Maps · © OpenMapTiles · © OpenStreetMap. Her kaynak kendi
/// sayfasına gider; dokunulabilir alan en az 44px yüksekliktedir.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  static const _sources = [
    _Source(
      '© Stadia Maps',
      'Stadia Maps, harita sağlayıcısı',
      MapConstants.stadiaAttributionUrl,
    ),
    _Source(
      '© OpenMapTiles',
      'OpenMapTiles, harita verisi',
      MapConstants.openMapTilesUrl,
    ),
    _Source(
      '© OpenStreetMap',
      'OpenStreetMap katkıcıları',
      MapConstants.copyrightUrl,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: AppColors.textPrimary);
    return Container(
      color: AppColors.surface.withValues(alpha: 0.85),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in _sources)
            Semantics(
              link: true,
              label: s.label,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => launchUrl(
                  Uri.parse(s.url),
                  mode: LaunchMode.externalApplication,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Center(child: Text(s.text, style: style)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Source {
  const _Source(this.text, this.label, this.url);
  final String text;
  final String label;
  final String url;
}
