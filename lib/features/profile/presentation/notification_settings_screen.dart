import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/error_retry.dart';
import '../domain/notification_settings.dart';
import 'providers/notification_settings_providers.dart';
import 'widgets/notification_switch_tile.dart';
import 'widgets/settings_group.dart';
import 'widgets/subpage_scaffold.dart';

/// Bildirim tercihleri. Push bildirimleri 2. aşamada; şimdilik yalnızca
/// tercih kaydedilir.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    NotificationSettings settings,
  ) async {
    try {
      await ref.read(notificationSettingsProvider.notifier).save(settings);
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Tercihin kaydedilemedi. Tekrar dene.')),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(notificationSettingsProvider);

    return SubpageScaffold(
      title: 'Bildirimler',
      body: settings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: ErrorRetry(
            message: 'Tercihlerin yüklenemedi.',
            onRetry: () => ref.invalidate(notificationSettingsProvider),
          ),
        ),
        data: (settings) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            SettingsGroup(
              children: [
                NotificationSwitchTile(
                  title: 'Favori işletmemde paket çıkınca',
                  description:
                      'Favorilerindeki bir işletme yeni paket eklediğinde '
                      'haber verelim. İşletme bazında Favoriler\'den '
                      'kapatabilirsin.',
                  value: settings.favoriteNewBag,
                  onChanged: (value) => _save(
                    context,
                    ref,
                    settings.copyWith(favoriteNewBag: value),
                  ),
                ),
                NotificationSwitchTile(
                  title: 'Teslim saatinden 30 dk önce hatırlat',
                  description:
                      'Rezerve ettiğin paketin teslim saati yaklaşınca '
                      'hatırlatalım.',
                  value: settings.pickupReminder,
                  onChanged: (value) => _save(
                    context,
                    ref,
                    settings.copyWith(pickupReminder: value),
                  ),
                ),
                NotificationSwitchTile(
                  title: 'Kampanya ve duyurular',
                  description: 'İndirimler ve yeni özelliklerden haberdar ol.',
                  value: settings.campaigns,
                  onChanged: (value) =>
                      _save(context, ref, settings.copyWith(campaigns: value)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Bildirimler yakında gönderilmeye başlayacak; '
                'tercihlerin şimdiden kaydedilir.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
