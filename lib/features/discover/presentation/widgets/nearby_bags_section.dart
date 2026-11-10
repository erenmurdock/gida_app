import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/error_retry.dart';
import '../../../../core/widgets/skeleton_box.dart';
import '../../../bag/presentation/providers/bag_providers.dart';
import '../providers/discover_providers.dart';
import 'empty_category_message.dart';
import 'nearby_bag_card.dart';

/// Yatay kaydırılan "Yakınındaki paketler" listesi.
class NearbyBagsSection extends ConsumerWidget {
  const NearbyBagsSection({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bags = ref.watch(filteredBagsProvider);

    return bags.when(
      loading: () => _HorizontalList(
        padding: padding,
        itemCount: 2,
        itemBuilder: (_, _) => const SkeletonBox(
          width: NearbyBagCard.width,
          height: NearbyBagCard.height,
        ),
      ),
      error: (_, _) => Padding(
        padding: padding,
        child: ErrorRetry(
          message: 'Paketler yüklenemedi.',
          onRetry: () => ref.invalidate(nearbyBagsProvider),
        ),
      ),
      data: (bags) {
        if (bags.isEmpty) {
          return Padding(padding: padding, child: const EmptyCategoryMessage());
        }
        return _HorizontalList(
          padding: padding,
          itemCount: bags.length,
          itemBuilder: (context, index) => NearbyBagCard(
            bag: bags[index],
            onTap: () => context.push(AppRoutes.bag(bags[index].id)),
          ),
        );
      },
    );
  }
}

class _HorizontalList extends StatelessWidget {
  const _HorizontalList({
    required this.padding,
    required this.itemCount,
    required this.itemBuilder,
  });

  final EdgeInsets padding;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: NearbyBagCard.height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: itemBuilder,
      ),
    );
  }
}
