import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/error_retry.dart';
import '../../domain/order_history_summary.dart';
import '../providers/order_providers.dart';
import 'past_order_tile.dart';
import 'savings_summary_card.dart';

/// Siparişlerim > Geçmiş: tasarruf özeti ve geçmiş siparişler.
class PastOrdersTab extends ConsumerWidget {
  const PastOrdersTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(pastOrdersProvider);
    final now = ref.watch(minuteClockProvider);

    return orders.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: ErrorRetry(
          message: 'Siparişler yüklenemedi.',
          onRetry: () => ref.invalidate(pastOrdersProvider),
        ),
      ),
      data: (orders) {
        final summary = OrderHistorySummary.fromOrders(orders);
        return RefreshIndicator(
          onRefresh: () => ref.refresh(pastOrdersProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              if (orders.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Text(
                    'Henüz geçmiş siparişin yok',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ),
              if (summary.bagCount > 0) ...[
                SavingsSummaryCard(summary: summary),
                const SizedBox(height: 12),
              ],
              for (final order in orders) ...[
                PastOrderTile(key: ValueKey(order.id), order: order, now: now),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }
}
