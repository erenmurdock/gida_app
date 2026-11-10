import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/order.dart';
import '../../domain/order_status.dart';

/// Yeşil onay işareti, "Paketin ayrıldı!" başlığı ve açıklama.
/// Sipariş artık aktif değilse durumuna uygun başlık gösterir.
class ConfirmationHeader extends StatelessWidget {
  const ConfirmationHeader({super.key, required this.order});

  final Order order;

  (IconData, String, String) get _content => switch (order.status) {
    OrderStatus.odendi => (
      Icons.check_rounded,
      'Paketin ayrıldı!',
      '${order.businessName} seni bekliyor. Teslim alırken bu kodu göster.',
    ),
    OrderStatus.teslimEdildi => (
      Icons.check_rounded,
      'Paketini teslim aldın',
      'Afiyet olsun! ${order.businessName} paketini kurtardın.',
    ),
    OrderStatus.iptalMusteri => (
      Icons.close_rounded,
      'Siparişin iptal edildi',
      'Ödediğin ücret kartına iade edilecek.',
    ),
    OrderStatus.iptalIsletme => (
      Icons.close_rounded,
      'Sipariş iptal edildi',
      '${order.businessName} siparişi iptal etti. Ödediğin ücret kartına '
          'iade edilecek.',
    ),
    OrderStatus.gelmedi => (
      Icons.close_rounded,
      'Paket teslim alınmadı',
      'Teslim saati içinde gelinmediği için ücret iade edilmez.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (icon, title, subtitle) = _content;
    final isPositive =
        order.status == OrderStatus.odendi ||
        order.status == OrderStatus.teslimEdildi;

    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isPositive ? AppColors.primary : AppColors.inactive,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 32, color: AppColors.onPrimary),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
