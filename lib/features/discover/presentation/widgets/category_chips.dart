import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../bag/domain/bag_category.dart';
import '../../../bag/presentation/widgets/category_style.dart';
import '../providers/discover_providers.dart';
import 'category_chip.dart';

/// Yatay kaydırılan kategori filtreleri.
class CategoryChips extends ConsumerWidget {
  const CategoryChips({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  /// Ekranda gösterilen seçenekler; `null` = "Tümü".
  static const _options = <BagCategory?>[
    null,
    BagCategory.firin,
    BagCategory.pastane,
    BagCategory.restoran,
    BagCategory.market,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedCategoryProvider);
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: _options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = _options[index];
          return CategoryChip(
            label: category?.label ?? 'Tümü',
            selected: category == selected,
            onTap: () =>
                ref.read(selectedCategoryProvider.notifier).state = category,
          );
        },
      ),
    );
  }
}
