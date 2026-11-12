import 'package:flutter/services.dart';

import '../../../../core/utils/phone_number.dart';

/// Yazılanı "5XX XXX XX XX" biçimine getirir: yalnızca rakam, en fazla 10 hane;
/// baştaki 0 ve yapıştırılan +90 atılır.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = PhoneNumber.groupNational(
      PhoneNumber.nationalDigits(newValue.text),
    );
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
