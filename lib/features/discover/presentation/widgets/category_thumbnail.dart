import 'package:flutter/material.dart';

import '../../domain/bag_category.dart';
import 'category_style.dart';

/// Gerçek fotoğraf gelene kadar kategori rengi + ikonu gösteren alan.
class CategoryThumbnail extends StatelessWidget {
  const CategoryThumbnail({
    super.key,
    required this.category,
    this.iconSize = 40,
    this.borderRadius = BorderRadius.zero,
  });

  final BagCategory category;
  final double iconSize;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: category.backgroundColor,
        borderRadius: borderRadius,
      ),
      child: Center(
        child: Icon(category.icon, size: iconSize, color: category.iconColor),
      ),
    );
  }
}
