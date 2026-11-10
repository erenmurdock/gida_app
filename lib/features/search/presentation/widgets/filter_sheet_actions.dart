import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Panelin altı: "Temizle" ve "X paketi göster".
class FilterSheetActions extends StatelessWidget {
  const FilterSheetActions({
    super.key,
    required this.count,
    required this.onClear,
    required this.onApply,
  });

  /// Yüklenirken `null`.
  final int? count;
  final VoidCallback onClear;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.titleSmall
        ?.copyWith(fontWeight: FontWeight.w800);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return Row(
      children: [
        SizedBox(
          height: 52,
          child: OutlinedButton(
            onPressed: onClear,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: BorderSide(color: AppColors.divider.withValues(alpha: 0.5)),
              shape: shape,
              textStyle: labelStyle,
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            child: const Text('Temizle'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: onApply,
              style: FilledButton.styleFrom(
                shape: shape,
                textStyle: labelStyle,
              ),
              child: Text(
                count == null ? 'Paketleri göster' : '$count paketi göster',
              ),
            ),
          ),
        ),
      ],
    );
  }
}
