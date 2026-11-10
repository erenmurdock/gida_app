import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/domain/bag.dart';

/// Ödeme öncesi iptal ve iade koşulları notu.
class CheckoutCancellationNote extends StatelessWidget {
  const CheckoutCancellationNote({
    super.key,
    required this.bag,
    required this.now,
  });

  final Bag bag;
  final DateTime now;

  /// "Bugün 17:00'ye kadar ücretsiz iptal edebilirsin. Sonrasında ve
  /// gelmezsen ücret iade edilmez."
  static String textFor(Bag bag, DateTime now) {
    if (!bag.canCancelForFree(now)) {
      return 'Bu sipariş için ücretsiz iptal süresi doldu. '
          'Gelmezsen ücret iade edilmez.';
    }
    final deadline = bag.cancellationDeadline;
    return '${Formatters.dayLabel(deadline, now)} '
        '${Formatters.timeWithDative(deadline)} kadar ücretsiz iptal '
        'edebilirsin. Sonrasında ve gelmezsen ücret iade edilmez.';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.verified_user_outlined,
            size: 16,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            textFor(bag, now),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}
