import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// "Bu pakette ne var?" başlığı ve işletmenin genel açıklaması.
class BagContentsSection extends StatelessWidget {
  const BagContentsSection({super.key, required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bu pakette ne var?',
          style: textTheme.titleMedium?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: textTheme.bodyLarge?.copyWith(
            color: AppColors.textPrimary,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
