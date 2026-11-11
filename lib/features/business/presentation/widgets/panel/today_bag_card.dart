import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../bag/domain/bag.dart';
import '../../../domain/bag_sale_status.dart';
import '../../../domain/bag_title.dart';
import 'status_tag.dart';

/// Bugünkü paket: saat, başlık · fiyat, durum, açıldı/satıldı/kaldı ve
/// "Düzenle" / "+ Paket ekle".
class TodayBagCard extends StatelessWidget {
  const TodayBagCard({
    super.key,
    required this.bag,
    required this.now,
    required this.onEdit,
    required this.onAddQuantity,
  });

  final Bag bag;
  final DateTime now;
  final VoidCallback onEdit;
  final VoidCallback onAddQuantity;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final status = bagSaleStatus(bag, now);
    final (statusBg, statusFg) = switch (status) {
      BagSaleStatus.yayinda => (AppColors.mintLight, AppColors.primary),
      BagSaleStatus.tukendi => (AppColors.coralLight, AppColors.danger),
      BagSaleStatus.rezervasyonKapandi ||
      BagSaleStatus.bitti => (AppColors.neutralLight, AppColors.textSecondary),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bugünkü paket · '
                        '${Formatters.timeRange(bag.pickupStart, bag.pickupEnd)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${bagTitleFor(bag.category)} · '
                        '${Formatters.price(bag.price)}',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusTag(
                  label: status.label,
                  background: statusBg,
                  foreground: statusFg,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _Stat(value: bag.totalCount, label: 'açıldı'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Stat(
                    value: bag.soldCount,
                    label: 'satıldı',
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Stat(value: bag.remainingCount, label: 'kaldı'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 48),
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.mintLight),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Düzenle'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onAddQuantity,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 48),
                    ),
                    child: const Text('+ Paket ekle'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.color = AppColors.textPrimary,
  });

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: textTheme.headlineSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
