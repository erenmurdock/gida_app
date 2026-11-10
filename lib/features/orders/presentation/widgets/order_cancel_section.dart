import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/order.dart';

/// Kırmızı "Siparişi iptal et · 17:00'ye kadar ücretsiz" butonu; süre
/// geçtiyse yerine "Ücretsiz iptal süresi doldu" notu.
class OrderCancelSection extends StatelessWidget {
  const OrderCancelSection({
    super.key,
    required this.order,
    required this.now,
    required this.cancelling,
    required this.onCancel,
  });

  final Order order;
  final DateTime now;
  final bool cancelling;
  final VoidCallback onCancel;

  /// "17:00'ye kadar" (bugünse), "Yarın 17:00'ye kadar" (değilse).
  static String deadlineText(Order order, DateTime now) {
    final deadline = order.cancellationDeadline;
    final day = Formatters.dayLabel(deadline, now);
    final time = '${Formatters.timeWithDative(deadline)} kadar';
    return day == 'Bugün' ? time : '$day $time';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (!order.canCancelForFree(now)) {
      return SizedBox(
        height: 44,
        child: Center(
          child: Text(
            'Ücretsiz iptal süresi doldu',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
    }

    return TextButton(
      onPressed: cancelling ? null : onCancel,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.danger,
        minimumSize: const Size.fromHeight(44),
      ),
      child: cancelling
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.danger,
              ),
            )
          : Text(
              'Siparişi iptal et · ${deadlineText(order, now)} ücretsiz',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
