import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/bag_category.dart';
import 'category_style.dart';

/// Gerçek fotoğraf gelene kadar kategori rengi + ikonu gösteren alan.
class CategoryThumbnail extends StatelessWidget {
  const CategoryThumbnail({
    super.key,
    required this.category,
    this.iconSize = 40,
    this.borderRadius = BorderRadius.zero,
    this.muted = false,
  });

  final BagCategory category;
  final double iconSize;
  final BorderRadius borderRadius;

  /// Gri görünüm (ör. işletmenin bugün paketi yok).
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: muted ? AppColors.neutralLight : category.backgroundColor,
        borderRadius: borderRadius,
      ),
      child: Center(
        child: Icon(
          category.icon,
          size: iconSize,
          color: muted ? AppColors.inactive : category.iconColor,
        ),
      ),
    );
  }
}
