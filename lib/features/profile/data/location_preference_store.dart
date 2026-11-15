import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/location_preference.dart';

/// Konum tercihinin cihazda kalıcı kopyası (`shared_preferences`).
///
/// KVKK: yalnızca seçim TÜRÜ ve semt KİMLİĞİ saklanır (`current` ya da
/// `district:<id>`); koordinat ve cihaz konumu asla yazılmaz. Okuma/yazma
/// hataları yutulur: tercih bozuksa ya da yazılamazsa uygulama varsayılanla
/// ("Mevcut konumum") çalışır.
class LocationPreferenceStore {
  LocationPreferenceStore(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'location_preference';
  static const _current = 'current';
  static const _districtPrefix = 'district:';

  /// Saklanan tercih; yok, bozuk ya da semt artık listede yoksa varsayılan.
  LocationPreference read() {
    const fallback = LocationPreference.currentLocation();
    try {
      final raw = _prefs.getString(key);
      if (raw == null || raw == _current) return fallback;
      if (!raw.startsWith(_districtPrefix)) return fallback;
      final id = raw.substring(_districtPrefix.length);
      for (final district in District.all) {
        if (district.id == id) return LocationPreference.district(district);
      }
      return fallback;
    } on Object {
      return fallback;
    }
  }

  Future<void> save(LocationPreference preference) async {
    final district = preference.district;
    try {
      await _prefs.setString(
        key,
        district == null ? _current : '$_districtPrefix${district.id}',
      );
    } on Object catch (error) {
      debugPrint('Konum tercihi yazılamadı: ${error.runtimeType}');
    }
  }

  /// Çıkış / hesap silme: cihazda hiçbir konum izi kalmaz.
  Future<void> clear() async {
    try {
      await _prefs.remove(key);
    } on Object catch (error) {
      debugPrint('Konum tercihi silinemedi: ${error.runtimeType}');
    }
  }
}
