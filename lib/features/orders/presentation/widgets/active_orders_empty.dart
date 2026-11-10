import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_state.dart';

/// Aktif sipariş yokken gösterilen boş durum.
class ActiveOrdersEmpty extends StatelessWidget {
  const ActiveOrdersEmpty({super.key, required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.shopping_bag_outlined,
      title: 'Henüz aktif siparişin yok',
      message: 'Yakınındaki paketlere göz at, akşamı birlikte kurtaralım.',
      actionLabel: 'Paketleri keşfet',
      onAction: onExplore,
    );
  }
}
