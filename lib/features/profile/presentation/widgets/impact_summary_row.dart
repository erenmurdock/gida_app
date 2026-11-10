import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../orders/domain/order_history_summary.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import 'impact_card.dart';

/// "X paket kurtardın" ve "Y ₺ tasarruf ettin" kartları. Siparişlerim >
/// Geçmiş'teki özetle aynı hesap ([OrderHistorySummary]).
class ImpactSummaryRow extends ConsumerWidget {
  const ImpactSummaryRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(pastOrdersProvider).value;
    final summary = orders == null
        ? null
        : OrderHistorySummary.fromOrders(orders);

    // Yüklenirken veya hata olursa sayı yerine "–".
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ImpactCard(
              value: summary == null ? '–' : '${summary.bagCount}',
              label: 'paket kurtardın',
              highlighted: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ImpactCard(
              value: summary == null ? '–' : Formatters.price(summary.savings),
              label: 'tasarruf ettin',
            ),
          ),
        ],
      ),
    );
  }
}
