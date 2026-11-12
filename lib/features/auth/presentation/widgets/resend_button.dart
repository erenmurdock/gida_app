import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// "Kodu tekrar gönder"; geri sayım bitene kadar kalan saniyeyi gösterir.
class ResendButton extends StatelessWidget {
  const ResendButton({
    super.key,
    required this.secondsLeft,
    required this.onPressed,
  });

  final int secondsLeft;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (secondsLeft > 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Yeni kod için $secondsLeft sn bekle',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
      );
    }
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
      child: const Text('Kodu tekrar gönder'),
    );
  }
}
