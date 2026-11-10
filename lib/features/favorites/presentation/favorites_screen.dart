import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_retry.dart';
import '../../bag/presentation/providers/bag_providers.dart';
import '../domain/favorite_business.dart';
import 'providers/favorites_providers.dart';
import 'widgets/favorite_business_card.dart';
import 'widgets/favorites_header.dart';

/// Favoriler sekmesi (tasarım: design/favoriler.png). Favoriler işletme
/// bazlıdır; her kart işletmenin bugünkü paket durumunu gösterir.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  void _remove(BuildContext context, WidgetRef ref, FavoriteBusiness item) {
    final notifier = ref.read(favoritesProvider.notifier);
    final id = item.business.id;
    notifier.setFavorite(id, false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Favorilerden çıkarıldı'),
          persist: false,
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () => notifier.setFavorite(id, true),
          ),
        ),
      );
  }

  Future<void> _refresh(WidgetRef ref) {
    ref.invalidate(favoritesProvider);
    return ref.refresh(nearbyBagsProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoriteBusinessesProvider);
    final items = favorites.value;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: FavoritesHeader(
                count: (items == null || items.isEmpty) ? null : items.length,
              ),
            ),
            Expanded(
              child: favorites.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: ErrorRetry(
                    message: 'Favoriler yüklenemedi.',
                    onRetry: () => _refresh(ref),
                  ),
                ),
                data: (items) => RefreshIndicator(
                  onRefresh: () => _refresh(ref),
                  child: items.isEmpty
                      ? ListView(
                          children: [
                            EmptyState(
                              icon: Icons.favorite_border,
                              iconColor: AppColors.secondary,
                              iconBackground: AppColors.coralLight,
                              title: 'Henüz favorin yok',
                              message:
                                  'Sevdiğin fırın ve restoranları kalple '
                                  'işaretle, paket çıkınca ilk sen haberdar ol.',
                              actionLabel: 'Paketleri keşfet',
                              onAction: () => context.go(AppRoutes.discover),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return FavoriteBusinessCard(
                              key: ValueKey(item.business.id),
                              item: item,
                              onOpenBag: () =>
                                  context.push(AppRoutes.bag(item.nextBag!.id)),
                              onRemove: () => _remove(context, ref, item),
                              onNotifyChanged: (value) => ref
                                  .read(favoritesProvider.notifier)
                                  .setNotify(item.business.id, value),
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
