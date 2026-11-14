import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/supabase/supabase_providers.dart';
import '../../data/device_token_repository.dart';
import '../../data/firebase_push_service.dart';
import '../../data/notification_permission_store.dart';
import '../../data/push_service.dart';

/// `Firebase.initializeApp` başarıyla çalıştı mı. `main` ezer; varsayılan
/// false olduğundan mock mod, iOS ve testlerde push katmanı no-op'tur.
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// `main`'de yüklenen örnekle ezilir. Yalnızca push etkinken okunur.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider ezilmeli'),
);

final pushServiceProvider = Provider<PushService>((ref) {
  final enabled =
      ref.watch(firebaseReadyProvider) &&
      ref.watch(dataSourceProvider) == DataSource.supabase &&
      defaultTargetPlatform == TargetPlatform.android;
  return enabled ? FirebasePushService() : const NoopPushService();
});

/// Push etkin değilse (mock, iOS, test) Supabase istemcisine hiç dokunmaz.
final deviceTokenRepositoryProvider = Provider<DeviceTokenRepository>((ref) {
  final enabled =
      ref.watch(pushServiceProvider).isAvailable &&
      ref.watch(dataSourceProvider) == DataSource.supabase;
  return enabled
      ? SupabaseDeviceTokenRepository(ref.watch(supabaseClientProvider))
      : const NoopDeviceTokenRepository();
});

final notificationPermissionStoreProvider =
    Provider<NotificationPermissionStore>(
      (ref) =>
          NotificationPermissionStore(ref.watch(sharedPreferencesProvider)),
    );

final pushRegistrationProvider = Provider<PushRegistration>((ref) {
  final registration = PushRegistration(
    ref.watch(pushServiceProvider),
    ref.watch(deviceTokenRepositoryProvider),
  );
  ref.onDispose(registration.dispose);
  return registration;
});

/// Token yaşam döngüsü. İzin verilmişse token sunucuya yazılır (her açılışta
/// `son_gorulme` tazelensin diye); verilmemişse (ayarlardan sonradan
/// kapatılmış olabilir) sunucudan silinir. Hatalar yutulur.
class PushRegistration {
  PushRegistration(this._push, this._tokens);

  final PushService _push;
  final DeviceTokenRepository _tokens;
  StreamSubscription<String>? _refresh;

  Future<void> sync() async {
    if (!_push.isAvailable) return;
    try {
      await _push.initialize();
      _refresh ??= _push.onTokenRefresh.listen(_onRefresh, onError: (_) {});
      final token = await _push.getToken();
      if (token == null) return;
      if (await _push.isPermissionGranted()) {
        await _tokens.register(token);
      } else {
        await _tokens.unregister(token);
      }
    } on Object catch (error) {
      debugPrint('Push token senkronu başarısız: $error');
    }
  }

  Future<void> _onRefresh(String token) async {
    try {
      if (await _push.isPermissionGranted()) await _tokens.register(token);
    } on Object catch (error) {
      debugPrint('Push token yenilemesi başarısız: $error');
    }
  }

  void dispose() => _refresh?.cancel();
}
