import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../favorites/presentation/providers/favorite_ids_provider.dart';
import 'circle_icon_button.dart';

/// Detay ekranındaki favori butonu; Keşfet kartlarıyla aynı durumu paylaşır.
class BagFavoriteButton extends ConsumerWidget {
  const BagFavoriteButton({super.key, required this.bagId});

  final String bagId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(
      favoriteIdsProvider.select((ids) => ids.contains(bagId)),
    );
    return CircleIconButton(
      icon: isFavorite ? Icons.favorite : Icons.favorite_border,
      iconColor: isFavorite ? AppColors.secondary : AppColors.textPrimary,
      tooltip: isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
      onPressed: () => ref.read(favoriteIdsProvider.notifier).toggle(bagId),
    );
  }
}
