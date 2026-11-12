import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/form_decoration.dart';
import '../form_label.dart';

/// "Normal değeri" ve "Satış fiyatı" yan yana; altında indirim yüzdesi.
class PriceFields extends StatelessWidget {
  const PriceFields({
    super.key,
    required this.originalPrice,
    required this.price,
    required this.discountPercent,
    required this.onChanged,
    this.enabled = true,
    this.originalPriceError,
    this.priceError,
  });

  final TextEditingController originalPrice;
  final TextEditingController price;
  final int? discountPercent;
  final VoidCallback onChanged;

  /// Satış başladıysa `false` (fiyatlar kilitli).
  final bool enabled;
  final String? originalPriceError;
  final String? priceError;

  /// "60", "59,90" veya "59.90" → sayı; geçersizse `null`.
  static double? parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  Widget _field(TextEditingController controller, String? error) => TextField(
    controller: controller,
    enabled: enabled,
    onChanged: (_) => onChanged(),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      LengthLimitingTextInputFormatter(8),
    ],
    decoration: filledInputDecoration(suffixText: '₺', errorText: error),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FormLabel('Normal değeri'),
                  _field(originalPrice, originalPriceError),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FormLabel('Satış fiyatı'),
                  _field(price, priceError),
                ],
              ),
            ),
          ],
        ),
        if (discountPercent case final percent?)
          FormNote(
            'Müşteri %$percent indirim görecek',
            color: AppColors.primary,
          ),
      ],
    );
  }
}
