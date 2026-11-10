import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

/// Mercan zeminli indirimli fiyat etiketi.
class PriceTag extends StatelessWidget {
  const PriceTag({super.key, required this.price});

  final double price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        Formatters.price(price),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppColors.onSecondary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Üstü çizili eski fiyat.
class OldPrice extends StatelessWidget {
  const OldPrice({super.key, required this.price});

  final double price;

  @override
  Widget build(BuildContext context) {
    return Text(
      Formatters.price(price),
      semanticsLabel: 'Eski fiyat ${Formatters.price(price)}',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: AppColors.inactive,
        decoration: TextDecoration.lineThrough,
        decorationColor: AppColors.inactive,
      ),
    );
  }
}
