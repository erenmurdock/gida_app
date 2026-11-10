import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../favorites/presentation/providers/favorite_ids_provider.dart';

/// Kart üzerindeki favori kalp butonu. Görünür daire 32px, dokunma alanı 44px.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.bagId});

  final String bagId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(
      favoriteIdsProvider.select((ids) => ids.contains(bagId)),
    );
    return Semantics(
      button: true,
      selected: isFavorite,
      label: isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.read(favoriteIdsProvider.notifier).toggle(bagId),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isFavorite ? Icons.favorite : Icons.favorite_border,
                size: 18,
                color: isFavorite ? AppColors.secondary : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
