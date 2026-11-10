import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/order.dart';

/// Aktif sipariş kartının üstündeki nane yeşili şerit: teslim aralığı ve
/// geri sayım.
class PickupCountdownStrip extends StatelessWidget {
  const PickupCountdownStrip({
    super.key,
    required this.order,
    required this.now,
  });

  final Order order;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: AppColors.onPrimary, fontWeight: FontWeight.w800);

    return Container(
      color: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.schedule, size: 16, color: AppColors.onPrimary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              Formatters.pickupWindow(
                order.pickupStart,
                order.pickupEnd,
                now: now,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Formatters.pickupCountdown(order.pickupStart, now),
            style: style,
          ),
        ],
      ),
    );
  }
}
