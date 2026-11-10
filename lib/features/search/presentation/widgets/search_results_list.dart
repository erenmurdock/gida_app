import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../profile/presentation/providers/location_preference_providers.dart';
import '../../../../core/router/app_router.dart';
import '../../../bag/domain/bag.dart';
import 'search_result_tile.dart';

/// Arama sonuçlarının liste görünümü.
class SearchResultsList extends ConsumerWidget {
  const SearchResultsList({super.key, required this.bags, required this.query});

  final List<Bag> bags;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: bags.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final bag = bags[index];
        return SearchResultTile(
          key: ValueKey(bag.id),
          bag: bag,
          distanceKm: ref.watch(distanceKmProvider(bag.location)),
          query: query,
          onTap: () => context.push(AppRoutes.bag(bag.id)),
        );
      },
    );
  }
}
