import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'info_row.dart';

/// Teslim saati ve adres bilgisini gösteren beyaz kart.
/// Paket detayında ve sipariş onayında kullanılır.
class PickupInfoCard extends StatelessWidget {
  const PickupInfoCard({
    super.key,
    required this.pickupLabel,
    required this.pickupWindow,
    required this.addressLabel,
    required this.address,
    required this.onDirections,
  });

  /// "Teslim alma" veya "Teslim alma · 1 paket".
  final String pickupLabel;

  /// "Bugün 19:00–20:00".
  final String pickupWindow;

  /// "Adres" veya "Adres · 0,4 km".
  final String addressLabel;
  final String address;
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
                label: pickupLabel,
                value: pickupWindow,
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
              label: addressLabel,
              value: address,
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
