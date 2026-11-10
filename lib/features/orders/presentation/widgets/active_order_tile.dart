import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bag/presentation/widgets/category_thumbnail.dart';
import '../../domain/order.dart';
import 'pickup_code_box.dart';
import 'pickup_countdown_strip.dart';

/// Siparişlerim > Aktif sekmesindeki sipariş kartı.
class ActiveOrderTile extends StatelessWidget {
  const ActiveOrderTile({
    super.key,
    required this.order,
    required this.now,
    required this.onOpen,
    this.onLongPress,
  });

  final Order order;
  final DateTime now;

  /// Karta veya "QR'ı göster"e dokununca.
  final VoidCallback onOpen;
  final VoidCallback? onLongPress;

  static const _radius = BorderRadius.all(Radius.circular(12));

  /// "Moda Caddesi, Kadıköy" → "Moda Caddesi".
  static String shortAddress(String address) => address.split(',').first.trim();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final details =
        '${order.quantity} paket · ${Formatters.price(order.totalPrice)} · '
        '${shortAddress(order.address)}';

    return Material(
      color: AppColors.surface,
      borderRadius: _radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PickupCountdownStrip(order: order, now: now),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      SizedBox.square(
                        dimension: 52,
                        child: CategoryThumbnail(
                          category: order.category,
                          iconSize: 26,
                          borderRadius: _radius,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.businessName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              details,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  PickupCodeBox(pickupCode: order.pickupCode, onShowQr: onOpen),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
