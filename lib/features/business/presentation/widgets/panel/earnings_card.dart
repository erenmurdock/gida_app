import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../domain/business_earnings.dart';
import 'status_tag.dart';

/// "Bu ay kazancın": toplam net, altında teslim ve gelmedi kalemleri; sağda
/// komisyonsuz dönemde kalan gün (ya da komisyon oranı). YALNIZCA sahip
/// görür; çalışan için panel bu kartı hiç kurmaz.
class EarningsCard extends StatelessWidget {
  const EarningsCard({
    super.key,
    required this.earnings,
    required this.freeDaysLeft,
    required this.commissionRate,
  });

  /// Yüklenirken `null`.
  final BusinessEarnings? earnings;
  final int freeDaysLeft;
  final double commissionRate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final percent = (commissionRate * 100).round();
    final earnings = this.earnings;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bu ay kazancın',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    earnings == null ? '–' : Formatters.price(earnings.net),
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (earnings != null)
                    Text(
                      'Teslim: ${Formatters.price(earnings.delivered.net)}'
                      ' · Gelmedi: ${Formatters.price(earnings.noShow.net)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (freeDaysLeft > 0)
              StatusTag(
                label: 'Komisyonsuz dönem\n$freeDaysLeft gün kaldı',
                background: AppColors.coralLight,
                foreground: AppColors.danger,
              )
            else
              StatusTag(
                label: 'Komisyon %$percent',
                background: AppColors.neutralLight,
                foreground: AppColors.textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}
