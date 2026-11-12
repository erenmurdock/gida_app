import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../favorites/presentation/favorite_feedback.dart';
import '../../../favorites/presentation/providers/favorites_providers.dart';

/// Kart üzerindeki favori kalp butonu. Görünür daire 32px, dokunma alanı 44px.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.businessId});

  /// Kalp paketin işletmesini favorilere ekler/çıkarır.
  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(isFavoriteBusinessProvider(businessId));
    return Semantics(
      button: true,
      selected: isFavorite,
      label: isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.toggleFavoriteWithFeedback(context, businessId),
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
