import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_providers.dart';
import '../domain/location_preference.dart';
import 'providers/location_preference_providers.dart';
import 'widgets/location_option_tile.dart';
import 'widgets/settings_group.dart';
import 'widgets/subpage_scaffold.dart';

/// Mesafelerin hesaplanacağı konum: cihaz konumu veya bir semt.
class LocationScreen extends ConsumerWidget {
  const LocationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preference = ref.watch(locationPreferenceProvider);
    final notifier = ref.read(locationPreferenceProvider.notifier);
    // Yalnızca "Mevcut konumum" seçiliyken cihaz konumu istenir.
    final deviceKnown = preference.usesCurrentLocation
        ? ref.watch(deviceLocationProvider) != null
        : null;

    return SubpageScaffold(
      title: 'Konum',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          SettingsGroup(
            children: [
              LocationOptionTile(
                icon: Icons.my_location,
                title: 'Mevcut konumumu kullan',
                subtitle: switch (deviceKnown) {
                  false =>
                    'Konum alınamadı; ${District.moda.label} kullanılıyor.',
                  _ => 'Konum izni gerekir. Konumun kaydedilmez.',
                },
                selected: preference.usesCurrentLocation,
                onTap: notifier.useCurrentLocation,
              ),
            ],
          ),
          const SizedBox(height: 22),
          SettingsGroup(
            title: 'Semt seç',
            children: [
              for (final district in District.all)
                LocationOptionTile(
                  icon: Icons.location_on_outlined,
                  title: district.name,
                  selected: preference.district?.id == district.id,
                  onTap: () => notifier.selectDistrict(district),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
