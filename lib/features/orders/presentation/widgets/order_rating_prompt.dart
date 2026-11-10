import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/order.dart';

/// "Paketi nasıl buldun?" ve 5 boş yıldız butonu.
class OrderRatingPrompt extends StatelessWidget {
  const OrderRatingPrompt({super.key, required this.onRate});

  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Paketi nasıl buldun?',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        for (var star = Order.minRating; star <= Order.maxRating; star++)
          IconButton(
            tooltip: '$star yıldız',
            onPressed: () => onRate(star),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
            iconSize: 26,
            icon: const Icon(Icons.star_outline_rounded, color: AppColors.star),
          ),
      ],
    );
  }
}
