import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// İçeriğin sürpriz olduğunu ve alerjen uyarısını gösteren bilgi kutusu.
class SurpriseNotice extends StatelessWidget {
  const SurpriseNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.textSecondary, height: 1.5);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.coralLight, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.card_giftcard,
              size: 18,
              color: AppColors.secondary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Sürpriz paket. ',
                    style: style?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const TextSpan(
                    text:
                        'İçerik güne göre değişir. Alerjin varsa teslim '
                        'almadan önce işletmeye danış.',
                  ),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
