import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/bag_category.dart';

/// Kategorinin arayüzdeki adı, ikonu ve renkleri.
extension BagCategoryStyle on BagCategory {
  String get label => switch (this) {
    BagCategory.firin => 'Fırın',
    BagCategory.pastane => 'Pastane',
    BagCategory.restoran => 'Restoran',
    BagCategory.market => 'Market',
    BagCategory.kafe => 'Kafe',
  };

  IconData get icon => switch (this) {
    BagCategory.firin => Icons.breakfast_dining_outlined,
    BagCategory.pastane => Icons.cake_outlined,
    BagCategory.restoran => Icons.ramen_dining_outlined,
    BagCategory.market => Icons.local_grocery_store_outlined,
    BagCategory.kafe => Icons.local_cafe_outlined,
  };

  bool get _isMint => switch (this) {
    BagCategory.firin || BagCategory.restoran || BagCategory.kafe => true,
    BagCategory.pastane || BagCategory.market => false,
  };

  /// Fotoğraf gelene kadar kullanılan açık zemin rengi.
  Color get backgroundColor =>
      _isMint ? AppColors.mintLight : AppColors.coralLight;

  Color get iconColor => _isMint ? AppColors.primary : AppColors.secondary;
}
