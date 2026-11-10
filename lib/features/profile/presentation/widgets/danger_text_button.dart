import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Ortalanmış kırmızı yazı butonu ("Çıkış yap", "Hesabımı sil").
class DangerTextButton extends StatelessWidget {
  const DangerTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.danger,
          minimumSize: const Size(120, 48),
          textStyle: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        child: Text(label),
      ),
    );
  }
}
