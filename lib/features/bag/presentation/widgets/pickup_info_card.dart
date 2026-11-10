import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../discover/domain/bag.dart';
import 'info_row.dart';

/// Teslim saati ve adres bilgisini gösteren beyaz kart.
class PickupInfoCard extends StatelessWidget {
  const PickupInfoCard({
    super.key,
    required this.bag,
    required this.now,
    required this.onDirections,
  });

  final Bag bag;
  final DateTime now;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InfoRow(
                icon: Icons.schedule,
                label: 'Teslim alma',
                value: Formatters.pickupWindow(
                  bag.pickupStart,
                  bag.pickupEnd,
                  now: now,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
              child: Divider(
                height: 1,
                thickness: 1,
                color: AppColors.divider.withValues(alpha: 0.25),
              ),
            ),
            InfoRow(
              icon: Icons.location_on_outlined,
              label: 'Adres · ${Formatters.distance(bag.distanceKm)}',
              value: bag.address,
              trailing: TextButton(
                onPressed: onDirections,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(
                  'Yol tarifi',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
