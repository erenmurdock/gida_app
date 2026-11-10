import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Aktif sipariş yokken gösterilen boş durum.
class ActiveOrdersEmpty extends StatelessWidget {
  const ActiveOrdersEmpty({super.key, required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: const BoxDecoration(
              color: AppColors.mintLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_bag_outlined,
              size: 56,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Henüz aktif siparişin yok',
            textAlign: TextAlign.center,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Yakınındaki paketlere göz at, akşamı birlikte kurtaralım.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: onExplore,
            style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
            child: const Text('Paketleri keşfet'),
          ),
        ],
      ),
    );
  }
}
