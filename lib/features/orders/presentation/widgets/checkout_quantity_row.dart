import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/order.dart';
import 'quantity_selector.dart';

/// "Paket adedi" etiketi, kişi başı sınır notu ve adet seçici.
class CheckoutQuantityRow extends StatelessWidget {
  const CheckoutQuantityRow({
    super.key,
    required this.quantity,
    required this.max,
    required this.onChanged,
  });

  final int quantity;
  final int max;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Paket adedi',
                style: textTheme.titleSmall?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Kişi başı en fazla ${Order.maxPerBusinessPerDay} paket',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        QuantitySelector(
          value: quantity,
          min: 1,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
