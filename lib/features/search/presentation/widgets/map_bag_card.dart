import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/widgets/category_thumbnail.dart';
import '../../../bag/presentation/widgets/price_tag.dart';

/// Haritada seçilen paketin alttaki özet kartı.
class MapBagCard extends StatelessWidget {
  const MapBagCard({
    super.key,
    required this.bag,
    required this.distanceKm,
    required this.onTap,
  });

  final Bag bag;
  final double distanceKm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    final remaining = bag.remainingCount == 1
        ? 'Son 1 paket'
        : '${bag.remainingCount} paket kaldı';

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shadowColor: AppColors.textPrimary.withValues(alpha: 0.3),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 56,
                child: CategoryThumbnail(
                  category: bag.category,
                  iconSize: 28,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bag.businessName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '$remaining · '
                      '${Formatters.timeRange(bag.pickupStart, bag.pickupEnd)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: secondary,
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${Formatters.distance(distanceKm)} · ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: secondary,
                          ),
                        ),
                        OldPrice(price: bag.originalPrice),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PriceTag(price: bag.price),
            ],
          ),
        ),
      ),
    );
  }
}
