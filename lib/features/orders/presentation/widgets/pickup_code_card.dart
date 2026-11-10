import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/order.dart';

/// İşletmenin okutacağı QR kod ve 6 haneli teslim kodu.
class PickupCodeCard extends StatelessWidget {
  const PickupCodeCard({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          children: [
            QrImageView(
              data: order.qrPayload,
              size: 180,
              padding: EdgeInsets.zero,
              backgroundColor: AppColors.surface,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: AppColors.textPrimary,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: AppColors.textPrimary,
              ),
              semanticsLabel: 'Teslim QR kodu',
            ),
            const SizedBox(height: 16),
            Text(
              'Teslim kodu',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              Formatters.pickupCode(order.pickupCode),
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
