import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/business_application.dart';
import '../../../domain/business_validators.dart';

/// 3. adım: özet, komisyon bilgisi ve sözleşme onayı.
class ConfirmStep extends StatelessWidget {
  const ConfirmStep({
    super.key,
    required this.application,
    required this.accepted,
    required this.onAcceptedChanged,
  });

  final BusinessApplication application;
  final bool accepted;
  final ValueChanged<bool> onAcceptedChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rows = [
      ('İşletme adı', application.name),
      ('Kategori', application.category.label),
      ('Adres', application.address),
      ('Yetkili', application.ownerName),
      ('Vergi kimlik no', application.taxNumber),
      ('IBAN', BusinessValidators.formatIban(application.iban)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final (index, (label, value)) in rows.indexed) ...[
                  if (index > 0) const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(
                          label,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          value,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.mintLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.percent, color: AppColors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'İlk ay komisyonsuz, sonrasında satış başına komisyon '
                  'alınır.',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Tüm satır dokunulabilir; en az 44px.
        Material(
          color: AppColors.transparent,
          child: CheckboxListTile(
            value: accepted,
            onChanged: (value) => onAcceptedChanged(value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            activeColor: AppColors.primary,
            title: Text(
              'KVKK aydınlatma metnini okudum, işletme sözleşmesini kabul '
              'ediyorum.',
              style: textTheme.bodyMedium,
            ),
          ),
        ),
      ],
    );
  }
}
