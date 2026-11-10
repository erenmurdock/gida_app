import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// "3 paket kaldı" / "Son 1 paket" etiketi.
class RemainingBadge extends StatelessWidget {
  const RemainingBadge({super.key, required this.count});

  final int count;

  String get _label => switch (count) {
    <= 0 => 'Tükendi',
    1 => 'Son 1 paket',
    _ => '$count paket kaldı',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        _label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
