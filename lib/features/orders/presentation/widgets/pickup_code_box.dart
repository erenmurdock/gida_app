import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

/// Açık nane kutuda teslim kodu ve "QR'ı göster" butonu.
class PickupCodeBox extends StatelessWidget {
  const PickupCodeBox({
    super.key,
    required this.pickupCode,
    required this.onShowQr,
  });

  final String pickupCode;
  final VoidCallback onShowQr;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.mintLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Teslim kodu',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  Formatters.pickupCode(pickupCode),
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: onShowQr,
            style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
            icon: const Icon(Icons.qr_code_2, size: 20),
            label: const Text("QR'ı göster"),
          ),
        ],
      ),
    );
  }
}
