import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/presentation/widgets/price_tag.dart';
import '../../domain/favorite_business.dart';

/// Açık nane kutu: "Bugün 3 paket var" / "Son 1 paket" + teslim saati ve
/// fiyat; ya da "Bugünkü paketler tükendi".
class BagAvailabilityBox extends StatelessWidget {
  const BagAvailabilityBox({super.key, required this.item});

  final FavoriteBusiness item;

  /// "Bugün 3 paket var", "Son 1 paket" veya "Bugünkü paketler tükendi".
  static String labelFor(FavoriteBusiness item) {
    if (item.nextBag == null) return 'Bugünkü paketler tükendi';
    final count = item.remainingCount;
    return count == 1 ? 'Son 1 paket' : 'Bugün $count paket var';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bag = item.nextBag;
    final isLast = bag != null && item.remainingCount == 1;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.mintLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  labelFor(item),
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: bag == null
                        ? AppColors.textPrimary
                        : isLast
                        ? AppColors.danger
                        : AppColors.primary,
                  ),
                ),
                if (bag != null)
                  Text(
                    Formatters.timeRange(bag.pickupStart, bag.pickupEnd),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
              ],
            ),
          ),
          if (bag != null) ...[
            OldPrice(price: bag.originalPrice),
            const SizedBox(width: 8),
            PriceTag(price: bag.price),
          ],
        ],
      ),
    );
  }
}
