import 'package:flutter/material.dart';

import '../../../../core/widgets/form_decoration.dart';
import 'phone_input_formatter.dart';

/// Sabit "+90" önekli, "5XX XXX XX XX" biçimli telefon alanı.
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.errorText,
    this.enabled = true,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final String? errorText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.telephoneNumberNational],
      inputFormatters: const [PhoneInputFormatter()],
      style: Theme.of(context).textTheme.titleMedium,
      decoration: filledInputDecoration(
        label: 'Cep telefonu',
        hint: '5XX XXX XX XX',
        errorText: errorText,
      ).copyWith(prefixText: '+90  '),
      onSubmitted: (_) => onSubmitted(),
    );
  }
}
