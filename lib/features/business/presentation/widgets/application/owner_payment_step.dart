import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/form_decoration.dart';
import '../../../domain/business_validators.dart';
import '../form_label.dart';

/// 2. adım: yetkili ad soyad, vergi kimlik no ve IBAN.
class OwnerPaymentStep extends StatelessWidget {
  const OwnerPaymentStep({
    super.key,
    required this.ownerName,
    required this.taxNumber,
    required this.iban,
  });

  final TextEditingController ownerName;
  final TextEditingController taxNumber;
  final TextEditingController iban;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: ownerName,
          decoration: filledInputDecoration(label: 'Yetkili ad soyad'),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          validator: (value) =>
              BusinessValidators.required(value, 'Yetkili ad soyad'),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: taxNumber,
          decoration: filledInputDecoration(
            label: 'Vergi kimlik numarası',
            helperText: 'Şahıs işletmesiyse 11 haneli T.C. kimlik numarası.',
          ),
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(11),
          ],
          validator: BusinessValidators.taxNumber,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: iban,
          decoration: filledInputDecoration(
            label: 'IBAN',
            hint: 'TR00 0000 0000 0000 0000 0000 00',
          ),
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          inputFormatters: [
            // Boşluklu girişe izin verilir; kaydederken silinir.
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9 ]')),
            LengthLimitingTextInputFormatter(34),
          ],
          validator: BusinessValidators.iban,
        ),
        const SizedBox(height: 8),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 6, right: 6),
              child: Icon(
                Icons.account_balance_outlined,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
            Expanded(
              child: FormNote(
                'Ödemeler bu hesaba aktarılır. Hesap, yetkili veya işletme '
                'adına olmalı.',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
