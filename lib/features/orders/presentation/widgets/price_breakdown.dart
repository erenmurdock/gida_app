import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

/// Paket fiyatı, kurtarılan değer ve toplam.
class PriceBreakdown extends StatelessWidget {
  const PriceBreakdown({
    super.key,
    required this.quantity,
    required this.unitPrice,
    required this.unitOriginalPrice,
  });

  final int quantity;
  final double unitPrice;
  final double unitOriginalPrice;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final total = unitPrice * quantity;
    final savings = (unitOriginalPrice - unitPrice) * quantity;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: AppColors.textSecondary,
    );
    final savingsStyle = textTheme.bodyMedium?.copyWith(
      color: AppColors.primary,
      fontWeight: FontWeight.w800,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Paket fiyatı ($quantity × ${Formatters.price(unitPrice)})',
                style: secondary,
              ),
            ),
            Text(Formatters.price(total), style: textTheme.bodyMedium),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.mintLight,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text('Kurtardığın değer', style: savingsStyle)),
              Text(
                '${Formatters.price(savings)} tasarruf',
                style: savingsStyle,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Divider(
            height: 1,
            thickness: 1,
            color: AppColors.divider.withValues(alpha: 0.25),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Toplam',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              Formatters.price(total),
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
