import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/widgets/category_thumbnail.dart';
import '../../../bag/presentation/widgets/price_tag.dart';

/// "Az önce eklendi" listesindeki kompakt satır.
class RecentBagTile extends ConsumerWidget {
  const RecentBagTile({super.key, required this.bag, this.onTap});

  final Bag bag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final distanceKm = ref.watch(distanceKmProvider(bag.location));
    final textTheme = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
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
                  iconSize: 26,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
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
                      '${Formatters.timeRange(bag.pickupStart, bag.pickupEnd)}'
                      ' · ${Formatters.distance(distanceKm)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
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
