import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Bugün paket yoksa: "Bugün henüz paket açmadın" ve büyük "Paket aç".
class NoBagCard extends StatelessWidget {
  const NoBagCard({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.shopping_bag_outlined,
              size: 36,
              color: AppColors.primary,
            ),
            const SizedBox(height: 10),
            Text(
              'Bugün henüz paket açmadın',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Gün sonunda kalacak ürünler için paket aç; seni favorileyenlere '
              'haber verelim.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Paket aç'),
            ),
          ],
        ),
      ),
    );
  }
}
