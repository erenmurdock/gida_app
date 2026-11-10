import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state.dart';
import '../../profile/presentation/widgets/subpage_scaffold.dart';

/// İşletme modu girişi. Şimdilik yalnızca "yakında" sayfası; paket ekleme,
/// rezervasyon listesi ve QR okuma burada olacak.
class BusinessModeScreen extends StatelessWidget {
  const BusinessModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SubpageScaffold(
      title: 'İşletme modu',
      body: Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.storefront_outlined,
            title: 'İşletme modu yakında',
            message:
                'Artan ürünlerini sürpriz paket olarak satabileceğin işletme '
                'paneli hazırlanıyor.',
          ),
        ),
      ),
    );
  }
}
