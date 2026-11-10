import 'package:flutter/material.dart';

import '../../../../core/widgets/confirm_dialog.dart';

/// Hesap silme onayı: neyin silineceğini açıklar. Onaylanırsa `true`.
Future<bool> showDeleteAccountDialog(BuildContext context) {
  final textTheme = Theme.of(context).textTheme;
  return showConfirmDialog(
    context,
    title: 'Hesabın silinsin mi?',
    confirmLabel: 'Hesabımı sil',
    destructive: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Hesabın kalıcı olarak silinir. Silinecekler:'),
        const SizedBox(height: 8),
        for (final item in const [
          'Ad soyad, telefon ve e-posta bilgilerin',
          'Sipariş geçmişin ve verdiğin puanlar',
          'Favori işletmelerin ve bildirim tercihlerin',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('•  $item'),
          ),
        const SizedBox(height: 8),
        Text(
          'Yasal olarak saklanması gereken ödeme kayıtları, saklama süresi '
          'dolunca silinir. Bu işlem geri alınamaz.',
          style: textTheme.bodySmall,
        ),
      ],
    ),
  );
}
