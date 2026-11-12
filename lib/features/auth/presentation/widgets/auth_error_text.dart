import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Giriş formlarının altındaki hata mesajı; yoksa yer kaplamaz.
class AuthErrorText extends StatelessWidget {
  const AuthErrorText(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        text,
        key: const Key('auth-error'),
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppColors.danger),
      ),
    );
  }
}
