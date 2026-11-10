import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/order_status.dart';

/// "Teslim alındı" / "İptal edildi" / "Teslim alınmadı" etiketi.
class OrderStatusTag extends StatelessWidget {
  const OrderStatusTag({super.key, required this.status});

  final OrderStatus status;

  static String labelFor(OrderStatus status) => switch (status) {
    OrderStatus.odendi => 'Ödendi',
    OrderStatus.teslimEdildi => 'Teslim alındı',
    OrderStatus.iptalMusteri || OrderStatus.iptalIsletme => 'İptal edildi',
    OrderStatus.gelmedi => 'Teslim alınmadı',
  };

  (Color, Color) get _colors => switch (status) {
    OrderStatus.teslimEdildi => (AppColors.mintLight, AppColors.primary),
    OrderStatus.gelmedi => (AppColors.coralLight, AppColors.danger),
    OrderStatus.odendi ||
    OrderStatus.iptalMusteri ||
    OrderStatus.iptalIsletme => (
      AppColors.neutralLight,
      AppColors.textSecondary,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        labelFor(status),
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground, fontWeight: FontWeight.w800),
      ),
    );
  }
}
