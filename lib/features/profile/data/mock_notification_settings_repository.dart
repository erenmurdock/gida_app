import '../domain/notification_settings.dart';
import 'notification_settings_repository.dart';

/// Tercihleri bellekte tutar; uygulama kapanınca varsayılana döner.
class MockNotificationSettingsRepository
    implements NotificationSettingsRepository {
  MockNotificationSettingsRepository({
    this.delay = const Duration(milliseconds: 300),
    NotificationSettings initial = const NotificationSettings(),
  }) : _settings = initial;

  final Duration delay;
  NotificationSettings _settings;

  @override
  Future<NotificationSettings> getSettings() async {
    await Future<void>.delayed(delay);
    return _settings;
  }

  @override
  Future<void> saveSettings(NotificationSettings settings) async {
    await Future<void>.delayed(delay);
    _settings = settings;
  }
}
