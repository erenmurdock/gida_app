import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../bag/presentation/widgets/category_thumbnail.dart';
import '../../domain/favorite_business.dart';
import 'bag_availability_box.dart';
import 'business_meta_row.dart';
import 'favorite_bell_button.dart';
import 'favorite_heart_button.dart';
import 'no_bag_notify_box.dart';

/// Favori işletme kartı. Bugün paketi varsa dokununca paket detayı açılır;
/// paketler tükendiyse kart soluk, bugün paket yoksa dokunulamaz.
class FavoriteBusinessCard extends StatelessWidget {
  const FavoriteBusinessCard({
    super.key,
    required this.item,
    required this.onOpenBag,
    required this.onRemove,
    required this.onNotifyChanged,
  });

  final FavoriteBusiness item;
  final VoidCallback onOpenBag;
  final VoidCallback onRemove;
  final ValueChanged<bool> onNotifyChanged;

  static const _radius = BorderRadius.all(Radius.circular(12));

  @override
  Widget build(BuildContext context) {
    final business = item.business;
    final hasBag = item.nextBag != null;

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 52,
                child: CategoryThumbnail(
                  category: business.category,
                  iconSize: 26,
                  borderRadius: _radius,
                  muted: !item.hasBagsToday,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      business.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    BusinessMetaRow(
                      business: business,
                      distanceKm: item.distanceKm,
                    ),
                  ],
                ),
              ),
              FavoriteBellButton(
                notify: item.notify,
                onChanged: onNotifyChanged,
              ),
              FavoriteHeartButton(onPressed: onRemove),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: item.hasBagsToday
                ? BagAvailabilityBox(item: item)
                : NoBagNotifyBox(
                    notify: item.notify,
                    onNotifyChanged: onNotifyChanged,
                  ),
          ),
        ],
      ),
    );

    return Opacity(
      opacity: item.isSoldOut ? 0.6 : 1,
      child: Material(
        color: AppColors.surface,
        borderRadius: _radius,
        clipBehavior: Clip.antiAlias,
        child: hasBag ? InkWell(onTap: onOpenBag, child: content) : content,
      ),
    );
  }
}
