import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/push_exception.dart';

/// Sunucudaki cihaz token'ları (`register_device_token` /
/// `unregister_device_token`). Tabloya doğrudan erişim yoktur.
abstract interface class DeviceTokenRepository {
  Future<void> register(String token);

  Future<void> unregister(String token);
}

class NoopDeviceTokenRepository implements DeviceTokenRepository {
  const NoopDeviceTokenRepository();

  @override
  Future<void> register(String token) async {}

  @override
  Future<void> unregister(String token) async {}
}

class SupabaseDeviceTokenRepository implements DeviceTokenRepository {
  SupabaseDeviceTokenRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<void> register(String token) async {
    try {
      await _client.rpc(
        'register_device_token',
        params: {'p_token': token, 'p_platform': 'android'},
      );
    } on PostgrestException catch (e) {
      throw pushExceptionFromPostgrest(e) ?? e;
    }
  }

  @override
  Future<void> unregister(String token) async {
    try {
      await _client.rpc('unregister_device_token', params: {'p_token': token});
    } on PostgrestException catch (e) {
      throw pushExceptionFromPostgrest(e) ?? e;
    }
  }
}

/// GD001 → oturum yok, 22023 → geçersiz parametre (programlama hatası);
/// diğerleri `null` (olduğu gibi yükselir).
PushException? pushExceptionFromPostgrest(PostgrestException e) =>
    switch (e.code) {
      'GD001' => const PushException(PushFailureKind.noSession),
      '22023' => const PushException(PushFailureKind.invalidParameter),
      _ => null,
    };
