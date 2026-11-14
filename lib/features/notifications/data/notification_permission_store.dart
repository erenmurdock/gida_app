import 'package:shared_preferences/shared_preferences.dart';

/// "İzin açıklaması bir kez gösterildi" bilgisi (cihazda kalıcı).
class NotificationPermissionStore {
  NotificationPermissionStore(this._prefs);

  final SharedPreferences _prefs;

  static const _key = 'notif_permission_asked';

  bool get asked => _prefs.getBool(_key) ?? false;

  Future<void> markAsked() => _prefs.setBool(_key, true);
}
