import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../orders/presentation/providers/order_providers.dart';
import 'widgets/settings_group.dart';
import 'widgets/subpage_scaffold.dart';

/// Kayıtlı kart ve "Kart ekle". Kart bilgisi uygulamada tutulmaz; gerçek
/// entegrasyonda ödeme sağlayıcısının saklı kart (token) altyapısı kullanılır.
class PaymentMethodsScreen extends ConsumerWidget {
  const PaymentMethodsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final method = ref.watch(paymentServiceProvider).savedMethod;
    final textTheme = Theme.of(context).textTheme;

    return SubpageScaffold(
      title: 'Ödeme yöntemleri',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          SettingsGroup(
            title: 'Kayıtlı kartlar',
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.credit_card,
                        size: 22,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          method.label,
                          style: textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        'Varsayılan',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(content: Text('Yakında'))),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: AppColors.primary),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Kart ekle'),
          ),
        ],
      ),
    );
  }
}
