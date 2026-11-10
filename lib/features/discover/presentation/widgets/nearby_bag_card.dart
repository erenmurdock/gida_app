import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/widgets/category_thumbnail.dart';
import '../../../bag/presentation/widgets/price_tag.dart';
import '../../../bag/presentation/widgets/remaining_badge.dart';
import 'favorite_button.dart';

/// "Yakınındaki paketler" yatay listesindeki kart.
class NearbyBagCard extends ConsumerWidget {
  const NearbyBagCard({super.key, required this.bag, this.onTap});

  final Bag bag;
  final VoidCallback? onTap;

  static const width = 264.0;
  static const height = 256.0;
  static const _imageHeight = 112.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final distanceKm = ref.watch(distanceKmProvider(bag.location));
    final textTheme = Theme.of(context).textTheme;
    final secondaryStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );

    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _imageHeight,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CategoryThumbnail(category: bag.category),
                    ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: RemainingBadge(count: bag.remainingCount),
                    ),
                    Positioned(
                      right: 2,
                      top: 2,
                      child: FavoriteButton(businessId: bag.businessId),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bag.businessName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        bag.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: secondaryStyle,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule,
                            size: 15,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${Formatters.timeRange(bag.pickupStart, bag.pickupEnd)}'
                              '  ·  ${Formatters.distance(distanceKm)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: secondaryStyle,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OldPrice(price: bag.originalPrice),
                          const SizedBox(width: 8),
                          PriceTag(price: bag.price),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
