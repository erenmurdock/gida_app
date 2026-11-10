import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/order.dart';

/// İptal onayı. Kullanıcı onaylarsa `true`.
Future<bool> showCancelOrderDialog(
  BuildContext context, {
  required Order order,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.transparent,
      title: const Text('Siparişi iptal et?'),
      content: Text(
        'Ödediğin ${Formatters.price(order.totalPrice)} kartına iade edilecek '
        've paket tekrar satışa açılacak.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          child: const Text('Vazgeç'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.danger,
            minimumSize: const Size(44, 44),
          ),
          child: const Text('İptal et'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
