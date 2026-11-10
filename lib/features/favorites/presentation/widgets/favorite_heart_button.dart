import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Favori kartındaki dolu mercan kalp (44px dokunma alanı).
class FavoriteHeartButton extends StatelessWidget {
  const FavoriteHeartButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Favorilerden çıkar',
      onPressed: onPressed,
      iconSize: 22,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      icon: const Icon(Icons.favorite, color: AppColors.secondary),
    );
  }
}
