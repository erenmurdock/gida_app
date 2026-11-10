import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/map_constants.dart';
import '../../../../core/theme/app_colors.dart';

/// Harita köşesindeki "© OpenStreetMap" atfı (OSM kullanım kuralı).
/// Dokununca telif sayfası açılır.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: '© OpenStreetMap katkıcıları',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => launchUrl(
          Uri.parse(MapConstants.copyrightUrl),
          mode: LaunchMode.externalApplication,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          color: AppColors.surface.withValues(alpha: 0.85),
          child: Text(
            '© OpenStreetMap',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
