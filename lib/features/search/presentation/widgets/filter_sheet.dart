import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/domain/bag_category.dart';
import '../../../orders/presentation/widgets/sheet_handle.dart';
import '../../domain/search_filters.dart';
import '../providers/search_providers.dart';
import 'filter_chip_button.dart';
import 'filter_limit_slider.dart';
import 'filter_section.dart';
import 'filter_sheet_actions.dart';

/// Filtre panelini açar. Değişiklikler "X paketi göster" ile uygulanır.
Future<void> showFilterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    barrierColor: AppColors.textPrimary.withValues(alpha: 0.55),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => const FilterSheet(),
  );
}

class FilterSheet extends ConsumerStatefulWidget {
  const FilterSheet({super.key});

  @override
  ConsumerState<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<FilterSheet> {
  /// Panelde düzenlenen taslak; uygulanana kadar arama değişmez.
  late SearchFilters _draft = ref.read(searchFiltersProvider);

  void _update(SearchFilters next) => setState(() => _draft = next);

  void _toggleCategory(BagCategory category) => _update(
    _draft.copyWith(
      categories: _draft.categories.contains(category)
          ? ({..._draft.categories}..remove(category))
          : {..._draft.categories, category},
    ),
  );

  void _toggleTag(String tag) => _update(
    _draft.copyWith(
      tags: _draft.tags.contains(tag)
          ? ({..._draft.tags}..remove(tag))
          : {..._draft.tags, tag},
    ),
  );

  void _apply() {
    ref.read(searchFiltersProvider.notifier).apply(_draft);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Taslağa göre canlı sonuç sayısı.
    final count = ref.watch(searchPreviewProvider(_draft)).value?.length;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: SheetHandle(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              'Filtreler',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilterSection(
                    title: 'Kategori',
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final category in BagCategory.values)
                          FilterChipButton(
                            label: category.label,
                            selected: _draft.categories.contains(category),
                            onTap: () => _toggleCategory(category),
                          ),
                      ],
                    ),
                  ),
                  FilterSection(
                    title: 'En yüksek fiyat',
                    value: _draft.maxPrice == null
                        ? 'Tümü'
                        : Formatters.price(_draft.maxPrice!),
                    child: FilterLimitSlider(
                      value: _draft.maxPrice,
                      min: SearchFilters.minPriceLimit,
                      max: SearchFilters.maxPriceLimit,
                      divisions: 25,
                      semanticLabel: 'En yüksek fiyat',
                      onChanged: (v) =>
                          _update(_draft.copyWith(maxPrice: () => v)),
                    ),
                  ),
                  FilterSection(
                    title: 'En fazla mesafe',
                    value: _draft.maxDistanceKm == null
                        ? 'Tümü'
                        : Formatters.distanceLimit(_draft.maxDistanceKm!),
                    child: FilterLimitSlider(
                      value: _draft.maxDistanceKm,
                      min: SearchFilters.minDistanceLimit,
                      max: SearchFilters.maxDistanceLimit,
                      divisions: 19,
                      semanticLabel: 'En fazla mesafe',
                      onChanged: (v) =>
                          _update(_draft.copyWith(maxDistanceKm: () => v)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Şimdi alınabilir',
                        style: textTheme.titleSmall?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        'Teslim saati başlamış paketler',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      value: _draft.availableNow,
                      activeThumbColor: AppColors.onPrimary,
                      activeTrackColor: AppColors.primary,
                      onChanged: (v) =>
                          _update(_draft.copyWith(availableNow: v)),
                    ),
                  ),
                  FilterSection(
                    title: 'Beslenme',
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final tag in BagTags.all)
                          FilterChipButton(
                            label: BagTags.label(tag),
                            selected: _draft.tags.contains(tag),
                            onTap: () => _toggleTag(tag),
                          ),
                      ],
                    ),
                  ),
                  FilterSection(
                    title: 'Sıralama',
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final sort in SearchSort.values)
                          FilterChipButton(
                            label: sort.label,
                            selected: _draft.sort == sort,
                            onTap: () => _update(_draft.copyWith(sort: sort)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: FilterSheetActions(
              count: count,
              onClear: () => _update(_draft.withoutFilters()),
              onApply: _apply,
            ),
          ),
        ],
      ),
    );
  }
}
