import '../domain/notification_settings.dart';

/// Bildirim tercihleri. Supabase'de kullanıcıya ait bir satır (RLS ile
/// yalnızca kendisi okur/yazar). Yalnızca
/// `notificationSettingsRepositoryProvider` değiştirilir.
abstract interface class NotificationSettingsRepository {
  Future<NotificationSettings> getSettings();

  Future<void> saveSettings(NotificationSettings settings);
}
