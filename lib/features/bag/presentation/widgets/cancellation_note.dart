import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../discover/domain/bag.dart';

/// "Bugün 17:00'ye kadar ücretsiz iptal" notu.
class CancellationNote extends StatelessWidget {
  const CancellationNote({super.key, required this.bag, required this.now});

  final Bag bag;
  final DateTime now;

  static String textFor(Bag bag, DateTime now) {
    if (!bag.canCancelForFree(now)) return 'Ücretsiz iptal süresi doldu';
    final deadline = bag.cancellationDeadline;
    return '${Formatters.dayLabel(deadline, now)} '
        '${Formatters.timeWithDative(deadline)} kadar ücretsiz iptal';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.verified_user_outlined,
          size: 16,
          color: AppColors.textSecondary,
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
