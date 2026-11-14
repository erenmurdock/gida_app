import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../notifications/presentation/providers/notification_permission_status_provider.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';

/// Sistem bildirim izni yoksa ekranın üstünde kısa uyarı kartı. Hiç
/// sorulmadıysa "Bildirimleri aç" izin ister; reddedildiyse "Ayarları aç"
/// sistem ayarlarına götürür. İzin verilince token kaydı tetiklenir. Push
/// yoksa ya da izin varsa hiçbir şey çizmez.
class NotificationPermissionCard extends ConsumerStatefulWidget {
  const NotificationPermissionCard({super.key});

  @override
  ConsumerState<NotificationPermissionCard> createState() =>
      _NotificationPermissionCardState();
}

class _NotificationPermissionCardState
    extends ConsumerState<NotificationPermissionCard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Ayarlardan dönünce izin değişmiş olabilir.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final push = ref.read(pushServiceProvider);
    if (!push.isAvailable) return;
    try {
      if (await push.isPermissionGranted()) {
        await ref.read(pushRegistrationProvider).sync();
      }
    } on Object catch (error) {
      debugPrint('Bildirim izni yenilenemedi: $error');
    }
    if (mounted) ref.invalidate(notificationPermissionStatusProvider);
  }

  Future<void> _enable() async {
    final push = ref.read(pushServiceProvider);
    try {
      // Sistem istemi gösterilecek: bağlamlı sheet sonradan tekrar sormasın.
      await ref.read(notificationPermissionStoreProvider).markAsked();
      if (await push.requestPermission()) {
        await ref.read(pushRegistrationProvider).sync();
      }
    } on Object catch (error) {
      debugPrint('Bildirim izni istenemedi: $error');
    }
    if (mounted) ref.invalidate(notificationPermissionStatusProvider);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref
        .watch(notificationPermissionStatusProvider)
        .maybeWhen(data: (s) => s, orElse: () => null);
    if (status == null ||
        status == NotificationPermissionStatus.unavailable ||
        status == NotificationPermissionStatus.granted) {
      return const SizedBox.shrink();
    }
    final notAsked = status == NotificationPermissionStatus.notAsked;
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.coralLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_off_outlined,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bildirimler kapalı',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            notAsked
                ? 'Paket çıkınca ve teslim saati yaklaşınca haber verebilmemiz '
                      'için bildirim iznine ihtiyacımız var.'
                : 'Bildirim izni kapalı. Aşağıdaki tercihler, izni telefonunun '
                      'ayarlarından açana kadar etkili olmaz.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: notAsked
                  ? _enable
                  : () => unawaited(ref.read(appSettingsOpenerProvider)()),
              child: Text(notAsked ? 'Bildirimleri aç' : 'Ayarları aç'),
            ),
          ),
        ],
      ),
    );
  }
}
