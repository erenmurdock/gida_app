import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/error_retry.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../data/supabase_notification_settings_repository.dart';
import '../domain/notification_settings.dart';
import 'providers/notification_settings_providers.dart';
import 'widgets/notification_permission_card.dart';
import 'widgets/notification_switch_tile.dart';
import 'widgets/settings_group.dart';
import 'widgets/subpage_scaffold.dart';

/// Bildirim tercihleri. Supabase modunda `notification_settings`'e yazılır
/// (kampanya satırı yok); üstte sistem izni uyarı kartı.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    NotificationSettings settings,
  ) async {
    try {
      await ref.read(notificationSettingsProvider.notifier).save(settings);
    } on Object catch (error) {
      if (!context.mounted) return;
      final message = error is NotificationSettingsFailure
          ? error.message
          : 'Tercihin kaydedilemedi. Tekrar dene.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(notificationSettingsProvider);
    // Kampanya tercihinin sunucuda karşılığı yok: yalnızca mock modda.
    final showCampaigns = !ref.watch(isSupabaseModeProvider);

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
            const NotificationPermissionCard(),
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
                if (showCampaigns)
                  NotificationSwitchTile(
                    title: 'Kampanya ve duyurular',
                    description:
                        'İndirimler ve yeni özelliklerden haberdar ol.',
                    value: settings.campaigns,
                    onChanged: (value) => _save(
                      context,
                      ref,
                      settings.copyWith(campaigns: value),
                    ),
                  ),
              ],
            ),
            if (showCampaigns) ...[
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
          ],
        ),
      ),
    );
  }
}
