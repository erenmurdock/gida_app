import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

/// Haritada fiyat etiketli işaretçi: mercan zemin, beyaz çerçeve; seçiliyse
/// nane yeşili ve daha büyük.
class PriceMarker extends StatelessWidget {
  const PriceMarker({
    super.key,
    required this.price,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  });

  static const size = Size(68, 36);
  static const selectedSize = Size(80, 44);

  final double price;
  final bool selected;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 12 : 9,
              vertical: selected ? 7 : 4,
            ),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.secondary,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.surface, width: 2),
            ),
            child: Text(
              Formatters.price(price),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: selected ? 15 : 13,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.onPrimary : AppColors.onSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
