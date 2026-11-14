import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../orders/presentation/providers/order_providers.dart';
import '../../bag/presentation/providers/bag_providers.dart';
import '../../profile/presentation/providers/location_preference_providers.dart';
import '../../search/presentation/providers/search_providers.dart';
import '../../search/presentation/widgets/view_mode_toggle.dart';
import 'providers/discover_providers.dart';
import 'widgets/active_order_section.dart';
import 'widgets/category_chips.dart';
import 'widgets/discover_header.dart';
import 'widgets/nearby_bags_section.dart';
import 'widgets/recent_bags_section.dart';
import 'widgets/search_bar_button.dart';
import 'widgets/section_header.dart';

/// Keşfet ekranı (tasarım: design/kesfet.png).
class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({super.key});

  static const _gutter = EdgeInsets.symmetric(horizontal: 20);

  Future<Object?> _refresh(WidgetRef ref) {
    ref.invalidate(activeOrdersProvider);
    return ref.refresh(nearbyBagsProvider.future);
  }

  /// Ara sekmesini liste görünümünde açar; Keşfet'te seçili kategori varsa
  /// Ara'nın kategori filtresi o kategoriyle gelir (yoksa kategori süzgeci
  /// temizlenir, tüm paketler listelenir).
  void _showAll(BuildContext context, WidgetRef ref) {
    final category = ref.read(selectedCategoryProvider);
    final notifier = ref.read(searchFiltersProvider.notifier);
    notifier.apply(
      ref
          .read(searchFiltersProvider)
          .copyWith(categories: category == null ? {} : {category}),
    );
    ref.read(searchBrowseAllProvider.notifier).state = true;
    ref.read(searchViewModeProvider.notifier).state = SearchViewMode.list;
    context.go(AppRoutes.search);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            children: [
              Padding(
                padding: _gutter,
                child: DiscoverHeader(
                  locationName: ref.watch(locationLabelProvider),
                  onLocationTap: () => context.push(AppRoutes.profileLocation),
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: _gutter,
                child: Text(
                  'Bugün neyi kurtarıyoruz?',
                  style: textTheme.headlineSmall?.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: _gutter,
                child: SearchBarButton(
                  onTap: () => context.go(AppRoutes.search),
                ),
              ),
              ActiveOrderSection(
                padding: _gutter.copyWith(top: 16),
                onTap: (order) => context.push(AppRoutes.order(order.id)),
              ),
              const SizedBox(height: 16),
              const CategoryChips(padding: _gutter),
              const SizedBox(height: 12),
              Padding(
                padding: _gutter,
                child: SectionHeader(
                  title: 'Yakınındaki paketler',
                  actionLabel: 'Tümünü gör',
                  onAction: () => _showAll(context, ref),
                ),
              ),
              const SizedBox(height: 8),
              const NearbyBagsSection(padding: _gutter),
              const SizedBox(height: 20),
              const Padding(
                padding: _gutter,
                child: SectionHeader(title: 'Az önce eklendi'),
              ),
              const SizedBox(height: 8),
              const Padding(padding: _gutter, child: RecentBagsSection()),
            ],
          ),
        ),
      ),
    );
  }
}
