import 'package:flutter/material.dart';

import '../../domain/bag.dart';
import 'bag_favorite_button.dart';
import 'category_thumbnail.dart';
import 'circle_icon_button.dart';
import 'remaining_badge.dart';

/// 232px üst görsel alanı: kategori zemini, geri / favori butonları
/// ve kalan paket etiketi. Durum çubuğunun altına kadar uzanır.
class BagHeroHeader extends StatelessWidget {
  const BagHeroHeader({super.key, required this.bag, required this.onBack});

  final Bag bag;
  final VoidCallback onBack;

  static const height = 232.0;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: CategoryThumbnail(category: bag.category, iconSize: 64),
          ),
          Positioned(
            left: 16,
            top: topInset + 8,
            child: CircleIconButton(
              icon: Icons.chevron_left,
              tooltip: 'Geri',
              onPressed: onBack,
            ),
          ),
          Positioned(
            right: 16,
            top: topInset + 8,
            child: BagFavoriteButton(businessId: bag.businessId),
          ),
          Positioned(
            left: 16,
            bottom: 16,
            child: RemainingBadge(count: bag.remainingCount),
          ),
        ],
      ),
    );
  }
}
