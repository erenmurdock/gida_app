import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/support_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/support_contact.dart';
import 'settings_group.dart';

/// Yardım ekranındaki "Bize ulaş": adres (seçilebilir), Kopyala, E-posta gönder.
class ContactSection extends ConsumerWidget {
  const ContactSection({super.key});

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return SettingsGroup(
      title: 'Bize ulaş',
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sorunun ya da önerin mi var? Genelde 1 iş günü içinde dönüş '
                'yapıyoruz.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                SupportConstants.email,
                style: textTheme.bodyLarge?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: () async {
                      await ref.read(supportContactProvider).copyAddress();
                      if (context.mounted) _snack(context, 'Adres kopyalandı');
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Kopyala'),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: () async {
                      final opened = await ref
                          .read(supportContactProvider)
                          .sendEmail();
                      if (!opened && context.mounted) {
                        _snack(
                          context,
                          'E-posta uygulaması açılamadı, adres kopyalandı',
                        );
                      }
                    },
                    icon: const Icon(Icons.mail_outline_rounded),
                    label: const Text('E-posta gönder'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
