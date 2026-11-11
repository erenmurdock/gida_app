import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../orders/presentation/widgets/quantity_selector.dart';

/// "+ Paket ekle": kaç paket ekleneceğini sorar; vazgeçilirse `null`.
Future<int?> showAddQuantityDialog(BuildContext context) => showDialog<int>(
  context: context,
  builder: (context) => const _AddQuantityDialog(),
);

class _AddQuantityDialog extends StatefulWidget {
  const _AddQuantityDialog();

  static const max = 20;

  @override
  State<_AddQuantityDialog> createState() => _AddQuantityDialogState();
}

class _AddQuantityDialogState extends State<_AddQuantityDialog> {
  int _count = 1;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: AppColors.transparent,
      title: const Text('Paket ekle'),
      content: Row(
        children: [
          const Expanded(child: Text('Eklenecek adet')),
          QuantitySelector(
            value: _count,
            min: 1,
            max: _AddQuantityDialog.max,
            onChanged: (value) => setState(() => _count = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_count),
          style: FilledButton.styleFrom(minimumSize: const Size(44, 44)),
          child: Text('$_count paket ekle'),
        ),
      ],
    );
  }
}
