import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';
import '../../../bag/presentation/widgets/category_thumbnail.dart';
import '../../../bag/presentation/widgets/price_tag.dart';
import 'highlighted_text.dart';

/// Kompakt arama sonucu: ikon kutusu, işletme, açıklama (aranan kelime
/// kalın), "saat · mesafe" ve fiyat.
class SearchResultTile extends StatelessWidget {
  const SearchResultTile({
    super.key,
    required this.bag,
    required this.distanceKm,
    required this.query,
    required this.onTap,
  });

  final Bag bag;
  final double distanceKm;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    final isLast = bag.remainingCount == 1;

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
                    HighlightedText(
                      text: bag.description,
                      query: query,
                      style: secondary,
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (isLast)
                            const TextSpan(
                              text: 'Son 1 paket',
                              style: TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          else
                            TextSpan(
                              text: Formatters.timeRange(
                                bag.pickupStart,
                                bag.pickupEnd,
                              ),
                            ),
                          TextSpan(
                            text: ' · ${Formatters.distance(distanceKm)}',
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: secondary,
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
