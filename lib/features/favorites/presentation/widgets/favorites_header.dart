import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// "Favorilerim" başlığı ve işletme sayısı.
class FavoritesHeader extends StatelessWidget {
  const FavoritesHeader({super.key, required this.count});

  /// `null` ise (yükleniyor / boş) alt satır gösterilmez.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Favorilerim',
          style: textTheme.headlineSmall?.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (count case final count?) ...[
          const SizedBox(height: 4),
          Text(
            '$count işletme · paket çıkınca sana haber veririz',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
