import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/mock_notification_settings_repository.dart';
import '../../data/notification_settings_repository.dart';
import '../../domain/notification_settings.dart';

/// Bildirim tercihlerinin kaynağı. Supabase'e geçişte yalnızca burası değişir.
final notificationSettingsRepositoryProvider =
    Provider<NotificationSettingsRepository>(
      (ref) => MockNotificationSettingsRepository(),
    );

/// Bildirim tercihleri. Anahtarlar anında tepki versin diye değişiklik önce
/// burada yapılır, sonra kaydedilir; hata olursa geri alınır.
final notificationSettingsProvider =
    AsyncNotifierProvider<NotificationSettingsNotifier, NotificationSettings>(
      NotificationSettingsNotifier.new,
    );

class NotificationSettingsNotifier extends AsyncNotifier<NotificationSettings> {
  @override
  Future<NotificationSettings> build() =>
      ref.watch(notificationSettingsRepositoryProvider).getSettings();

  Future<void> save(NotificationSettings settings) async {
    final before = state.value;
    if (before == null || before == settings) return;
    state = AsyncData(settings);
    try {
      await ref
          .read(notificationSettingsRepositoryProvider)
          .saveSettings(settings);
    } on Exception {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}
