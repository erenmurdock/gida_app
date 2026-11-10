import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';
import '../../domain/search_filters.dart';
import '../providers/search_providers.dart';
import 'filter_chip_button.dart';

/// Yatay kaydırılan hızlı filtreler: "Şimdi alınabilir", "2 km içinde",
/// "100 ₺ altı", "Vegan".
class QuickFilterChips extends ConsumerWidget {
  const QuickFilterChips({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(searchFiltersProvider);
    final notifier = ref.read(searchFiltersProvider.notifier);

    final chips = [
      FilterChipButton(
        label: 'Şimdi alınabilir',
        selected: filters.availableNow,
        onTap: notifier.toggleAvailableNow,
      ),
      FilterChipButton(
        label:
            '${Formatters.distanceLimit(SearchFilters.quickDistanceKm)} içinde',
        selected: filters.isWithinQuickDistance,
        onTap: notifier.toggleQuickDistance,
      ),
      FilterChipButton(
        label: '${Formatters.price(SearchFilters.quickMaxPrice)} altı',
        selected: filters.isUnderQuickPrice,
        onTap: notifier.toggleQuickPrice,
      ),
      FilterChipButton(
        label: BagTags.label(BagTags.vegan),
        selected: filters.tags.contains(BagTags.vegan),
        onTap: () => notifier.toggleTag(BagTags.vegan),
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(spacing: 8, children: chips),
    );
  }
}
