import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../favorites/presentation/favorite_feedback.dart';
import '../../../favorites/presentation/providers/favorites_providers.dart';
import 'circle_icon_button.dart';

/// Detay ekranındaki favori butonu; Keşfet kartlarıyla aynı durumu paylaşır.
class BagFavoriteButton extends ConsumerWidget {
  const BagFavoriteButton({super.key, required this.businessId});

  /// Kalp paketin işletmesini favorilere ekler/çıkarır.
  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(isFavoriteBusinessProvider(businessId));
    return CircleIconButton(
      icon: isFavorite ? Icons.favorite : Icons.favorite_border,
      iconColor: isFavorite ? AppColors.secondary : AppColors.textPrimary,
      tooltip: isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
      onPressed: () => ref.toggleFavoriteWithFeedback(context, businessId),
    );
  }
}
