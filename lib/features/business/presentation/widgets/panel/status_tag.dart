import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Küçük yuvarlak köşeli durum etiketi ("Yayında", "Teslim edildi").
class StatusTag extends StatelessWidget {
  const StatusTag({
    super.key,
    required this.label,
    this.background = AppColors.mintLight,
    this.foreground = AppColors.primary,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        textAlign: TextAlign.end,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground, fontWeight: FontWeight.w800),
      ),
    );
  }
}
