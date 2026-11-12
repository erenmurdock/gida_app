import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/form_decoration.dart';

/// 6 haneli SMS kodu alanı; 6. hane girilince [onCompleted] çağrılır.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    required this.onCompleted,
    this.enabled = true,
  });

  static const length = 6;

  final TextEditingController controller;
  final ValueChanged<String> onCompleted;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(length),
      ],
      style: Theme.of(context).textTheme.headlineMedium
          ?.copyWith(letterSpacing: 8),
      decoration: filledInputDecoration(hint: '••••••'),
      onChanged: (value) {
        if (value.length == length) onCompleted(value);
      },
    );
  }
}
