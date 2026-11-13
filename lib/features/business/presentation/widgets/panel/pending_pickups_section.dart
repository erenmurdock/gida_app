import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../orders/domain/order.dart';
import '../../../../orders/domain/order_status.dart';
import '../../../../profile/domain/app_user.dart';
import '../../../domain/business_stats.dart';
import 'status_tag.dart';

/// "Teslim bekleyenler": bugünkü siparişler, müşteri adı (ad + soyadın baş
/// harfi), adet, kodun son 3 hanesi ve durum.
class PendingPickupsSection extends StatelessWidget {
  const PendingPickupsSection({super.key, required this.orders});

  /// İptaller hariç, bekleyenler önce.
  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final waiting = orders.where((order) => order.isActive);
    final people = {for (final order in waiting) order.customerId}.length;
    final bags = waiting.fold(0, (sum, order) => sum + order.quantity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Teslim bekleyenler',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            Text(
              '$people kişi · $bags paket',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: orders.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Bugün henüz sipariş yok.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final (index, order) in orders.indexed) ...[
                      if (index > 0)
                        Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: AppColors.divider.withValues(alpha: 0.25),
                        ),
                      _PickupRow(order: order),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _PickupRow extends StatelessWidget {
  const _PickupRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final waiting = order.isActive;
    final code = order.pickupCode;
    final codeEnd = code.length > 3 ? code.substring(code.length - 3) : code;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: waiting ? AppColors.mintLight : AppColors.neutralLight,
                shape: BoxShape.circle,
              ),
              child: Text(
                initialsOf(order.customerName),
                style: textTheme.labelLarge?.copyWith(
                  color: waiting ? AppColors.primary : AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customerShortName(order.customerName),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    // Supabase'de işletme tarafına kod gelmez: "kod sonu" yok.
                    codeEnd.isEmpty
                        ? '${order.quantity} paket'
                        : '${order.quantity} paket · kod sonu $codeEnd',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            switch (order.status) {
              OrderStatus.odendi => Text(
                'Bekliyor',
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              OrderStatus.teslimEdildi => const StatusTag(
                label: 'Teslim edildi',
              ),
              OrderStatus.gelmedi => const StatusTag(
                label: 'Gelmedi',
                background: AppColors.coralLight,
                foreground: AppColors.danger,
              ),
              _ => const StatusTag(
                label: 'İptal edildi',
                background: AppColors.neutralLight,
                foreground: AppColors.textSecondary,
              ),
            },
          ],
        ),
      ),
    );
  }
}
