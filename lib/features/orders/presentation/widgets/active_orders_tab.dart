import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/error_retry.dart';
import '../providers/order_providers.dart';
import 'active_order_tile.dart';
import 'active_orders_empty.dart';

/// Siparişlerim > Aktif: teslim alınmayı bekleyen siparişler.
class ActiveOrdersTab extends ConsumerWidget {
  const ActiveOrdersTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(activeOrdersProvider);
    final now = ref.watch(minuteClockProvider);

    return orders.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: ErrorRetry(
          message: 'Siparişler yüklenemedi.',
          onRetry: () => ref.invalidate(activeOrdersProvider),
        ),
      ),
      data: (orders) => RefreshIndicator(
        onRefresh: () => ref.refresh(activeOrdersProvider.future),
        child: orders.isEmpty
            ? ListView(
                children: [
                  ActiveOrdersEmpty(
                    onExplore: () => context.go(AppRoutes.discover),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  for (final order in orders) ...[
                    ActiveOrderTile(
                      key: ValueKey(order.id),
                      order: order,
                      now: now,
                      onOpen: () => context.push(AppRoutes.order(order.id)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Teslim saati gelince işletmeye git ve QR kodunu göster.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
      ),
    );
  }
}
