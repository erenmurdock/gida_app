import 'package:flutter/material.dart';

import '../../../../orders/presentation/widgets/quantity_selector.dart';
import '../form_label.dart';

/// "Paket adedi" ve adet seçici. Düzenlerken alt sınır satılan adettir.
class QuantityCard extends StatelessWidget {
  const QuantityCard({
    super.key,
    required this.value,
    required this.min,
    required this.onChanged,
    this.soldCount = 0,
    this.error,
  });

  final int value;
  final int min;
  final int soldCount;
  final ValueChanged<int> onChanged;
  final String? error;

  static const max = 99;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Paket adedi',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                QuantitySelector(
                  value: value,
                  min: min,
                  max: max,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
        if (error case final error?)
          FormNote(error, isError: true)
        else if (soldCount > 0)
          FormNote('$soldCount paket satıldı; adet bundan az olamaz.'),
      ],
    );
  }
}
