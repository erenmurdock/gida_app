import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../discover/domain/bag.dart';
import '../../../discover/presentation/widgets/price_tag.dart';

/// Ekranın altında sabit duran fiyat ve "Rezerve et ve öde" barı.
class BagPriceBar extends StatelessWidget {
  const BagPriceBar({
    super.key,
    required this.bag,
    required this.now,
    required this.onReserve,
  });

  final Bag bag;
  final DateTime now;
  final VoidCallback onReserve;

  String get _buttonLabel {
    if (bag.isSoldOut) return 'Tükendi';
    if (!bag.isReservationOpen(now)) return 'Rezervasyon kapandı';
    return 'Rezerve et ve öde';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final enabled = bag.canReserve(now);

    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OldPrice(price: bag.originalPrice),
                  Text(
                    Formatters.price(bag.price),
                    style: textTheme.headlineSmall?.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: enabled ? onReserve : null,
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(_buttonLabel),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
