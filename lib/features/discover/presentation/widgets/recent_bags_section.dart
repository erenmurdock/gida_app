import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/widgets/skeleton_box.dart';
import '../providers/discover_providers.dart';
import 'recent_bag_tile.dart';

/// Dikey "Az önce eklendi" listesi.
///
/// Hata durumunda "Tekrar dene" butonu zaten üstteki listede gösterildiği
/// için burada hiçbir şey çizilmez.
class RecentBagsSection extends ConsumerWidget {
  const RecentBagsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bags = ref.watch(recentBagsProvider);

    return bags.when(
      loading: () => const Column(
        children: [
          SkeletonBox(height: 80),
          SizedBox(height: 10),
          SkeletonBox(height: 80),
        ],
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (bags) => Column(
        children: [
          for (final bag in bags) ...[
            RecentBagTile(
              bag: bag,
              onTap: () => context.push(AppRoutes.bag(bag.id)),
            ),
            if (bag != bags.last) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
