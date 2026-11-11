import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Form alanı üstündeki kalın başlık; isteğe bağlı ikincil ek
/// ("Etiketler (isteğe bağlı)").
class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key, this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          text: text,
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          children: [
            if (note case final note?)
              TextSpan(
                text: ' $note',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Alan altındaki küçük ikincil açıklama veya hata.
class FormNote extends StatelessWidget {
  const FormNote(this.text, {super.key, this.isError = false, this.color});

  final String text;
  final bool isError;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color:
              color ?? (isError ? AppColors.danger : AppColors.textSecondary),
          fontWeight: isError || color != null ? FontWeight.w700 : null,
        ),
      ),
    );
  }
}
