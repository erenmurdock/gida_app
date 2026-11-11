import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Beyaz zeminli, 12px yuvarlak form alanı (Kişisel bilgiler, işletme
/// başvurusu, paket formu).
InputDecoration filledInputDecoration({
  String? label,
  String? hint,
  String? suffixText,
  String? helperText,
  String? errorText,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixText: suffixText,
    helperText: helperText,
    helperMaxLines: 2,
    errorText: errorText,
    errorMaxLines: 2,
    filled: true,
    fillColor: AppColors.surface,
    border: border(AppColors.divider),
    enabledBorder: border(AppColors.divider.withValues(alpha: 0.4)),
    focusedBorder: border(AppColors.primary, 2),
  );
}
