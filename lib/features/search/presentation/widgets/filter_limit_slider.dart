import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Üst sınır kaydırıcısı. En sağdaki değer "sınırsız" (`null`) demektir.
class FilterLimitSlider extends StatelessWidget {
  const FilterLimitSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.semanticLabel,
    required this.onChanged,
  });

  /// `null` = sınırsız (kaydırıcı en sağda).
  final double? value;
  final double min;
  final double max;
  final int divisions;
  final String semanticLabel;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: AppColors.primary,
        inactiveTrackColor: AppColors.mintLight,
        thumbColor: AppColors.primary,
        overlayColor: AppColors.primary.withValues(alpha: 0.12),
        activeTickMarkColor: AppColors.transparent,
        inactiveTickMarkColor: AppColors.transparent,
      ),
      child: Semantics(
        label: semanticLabel,
        child: Slider(
          value: (value ?? max).clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: (v) => onChanged(v >= max ? null : v),
        ),
      ),
    );
  }
}
