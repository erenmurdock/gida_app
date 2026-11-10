import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Seçili kategoride paket olmadığında gösterilir.
class EmptyCategoryMessage extends StatelessWidget {
  const EmptyCategoryMessage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        'Bu kategoride şu an paket yok.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
