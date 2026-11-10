import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/order_providers.dart';
import 'widgets/active_orders_tab.dart';
import 'widgets/orders_tab_selector.dart';
import 'widgets/past_orders_tab.dart';

/// Siparişlerim sekmesi (tasarım: design/siparislerim.png,
/// design/siparislerim_gecmis.png).
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final activeCount = ref.watch(activeOrdersProvider).value?.length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Text(
                'Siparişlerim',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: OrdersTabSelector(
                labels: [
                  activeCount == null ? 'Aktif' : 'Aktif ($activeCount)',
                  'Geçmiş',
                ],
                selectedIndex: _tab,
                onChanged: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? const ActiveOrdersTab()
                  : const PastOrdersTab(),
            ),
          ],
        ),
      ),
    );
  }
}
