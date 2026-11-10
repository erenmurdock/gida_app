import 'package:flutter/material.dart';

import '../../../discover/domain/bag.dart';
import '../../../discover/presentation/widgets/category_thumbnail.dart';
import '../../../discover/presentation/widgets/remaining_badge.dart';
import 'bag_favorite_button.dart';
import 'circle_icon_button.dart';

/// 232px üst görsel alanı: kategori zemini, geri / paylaş / favori butonları
/// ve kalan paket etiketi. Durum çubuğunun altına kadar uzanır.
class BagHeroHeader extends StatelessWidget {
  const BagHeroHeader({
    super.key,
    required this.bag,
    required this.onBack,
    required this.onShare,
  });

  final Bag bag;
  final VoidCallback onBack;
  final VoidCallback onShare;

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
            child: Row(
              children: [
                CircleIconButton(
                  icon: Icons.ios_share,
                  tooltip: 'Paylaş',
                  onPressed: onShare,
                ),
                const SizedBox(width: 8),
                BagFavoriteButton(bagId: bag.id),
              ],
            ),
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
