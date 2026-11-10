import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../orders/domain/order.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import 'active_order_card.dart';

/// En yakın teslim saatli aktif sipariş varsa kartı gösterir; yoksa (veya
/// yüklenirken) hiçbir şey.
class ActiveOrderSection extends ConsumerWidget {
  const ActiveOrderSection({
    super.key,
    required this.onTap,
    this.padding = EdgeInsets.zero,
  });

  final ValueChanged<Order> onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(nextActiveOrderProvider).value;
    if (order == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: ActiveOrderCard(order: order, onTap: () => onTap(order)),
    );
  }
}
