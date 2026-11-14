import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/notification_settings.dart';
import 'notification_settings_repository.dart';

/// Bildirim tercihi kaydedilemedi/okunamadı; [message] kullanıcıya olduğu
/// gibi gösterilir.
class NotificationSettingsFailure implements Exception {
  const NotificationSettingsFailure(this.message);

  final String message;

  @override
  String toString() => 'NotificationSettingsFailure: $message';
}

/// Supabase `notification_settings`: kullanıcının kendi satırı (RLS). Satır
/// yoksa iki tercih de AÇIK sayılır. `campaigns` sunucuda yok (Supabase
/// modunda ekranda gösterilmez), her zaman false.
class SupabaseNotificationSettingsRepository
    implements NotificationSettingsRepository {
  SupabaseNotificationSettingsRepository(
    this._client, {
    String? Function()? currentUserId,
  }) : _currentUserId = currentUserId ?? (() => _client.auth.currentUser?.id);

  final SupabaseClient _client;
  final String? Function() _currentUserId;

  static const _table = 'notification_settings';
  static const _duplicateKey = '23505';

  String get _userId =>
      _currentUserId() ??
      (throw const NotificationSettingsFailure(
        'Tercihlerini kaydetmek için giriş yapmalısın.',
      ));

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on NotificationSettingsFailure {
      rethrow;
    } on Exception {
      throw const NotificationSettingsFailure(
        'Bildirim tercihleri güncellenemedi. Bağlantını kontrol edip tekrar '
        'dene.',
      );
    }
  }

  @override
  Future<NotificationSettings> getSettings() => _guard(() async {
    final row = await _client
        .from(_table)
        .select('paket_cikti, teslim_hatirlatma')
        .eq('user_id', _userId)
        .maybeSingle();
    return NotificationSettings(
      favoriteNewBag: (row?['paket_cikti'] as bool?) ?? true,
      pickupReminder: (row?['teslim_hatirlatma'] as bool?) ?? true,
      campaigns: false,
    );
  });

  @override
  Future<void> saveSettings(NotificationSettings settings) => _guard(() async {
    final userId = _userId;
    final values = {
      'paket_cikti': settings.favoriteNewBag,
      'teslim_hatirlatma': settings.pickupReminder,
    };

    // UPSERT KULLANILMAZ: `on conflict do update` user_id'yi de set eder, oysa
    // update yetkisi yalnızca iki sütunda (sütun bazlı GRANT) → 42501.
    Future<bool> update() async {
      final rows = await _client
          .from(_table)
          .update(values)
          .eq('user_id', userId)
          .select('user_id');
      return rows.isNotEmpty;
    }

    if (await update()) return;
    try {
      await _client.from(_table).insert({'user_id': userId, ...values});
    } on PostgrestException catch (e) {
      if (e.code != _duplicateKey) rethrow;
      // Eşzamanlı ilk yazım satırı oluşturdu: bir kez daha güncelle.
      await update();
    }
  });
}
