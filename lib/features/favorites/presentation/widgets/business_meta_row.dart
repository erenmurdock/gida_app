import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/presentation/widgets/category_style.dart';
import '../../../business/domain/business.dart';

/// "★ 4,7 · Fırın · 0,4 km".
class BusinessMetaRow extends StatelessWidget {
  const BusinessMetaRow({
    super.key,
    required this.business,
    required this.distanceKm,
  });

  final Business business;
  final double distanceKm;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        const Icon(Icons.star_rounded, size: 16, color: AppColors.star),
        const SizedBox(width: 4),
        Text(
          Formatters.rating(business.rating),
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        Flexible(
          child: Text(
            ' · ${business.category.label} · '
            '${Formatters.distance(distanceKm)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
