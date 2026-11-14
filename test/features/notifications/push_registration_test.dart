import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/notifications/firebase_bootstrap.dart';
import 'package:gida_app/features/notifications/data/device_token_repository.dart';
import 'package:gida_app/features/notifications/data/push_service.dart';
import 'package:gida_app/features/notifications/domain/notification_channels.dart';
import 'package:gida_app/features/notifications/domain/push_exception.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_providers.dart';

import '../auth/supabase_test_client.dart';
import 'fakes.dart';

void main() {
  late List<String> log;
  late FakeDeviceTokenRepository tokens;

  setUp(() {
    log = [];
    tokens = FakeDeviceTokenRepository(log: log);
  });

  PushRegistration registration(FakePushService push) =>
      PushRegistration(push, tokens);

  group('PushRegistration.sync', () {
    test('izin verilmişse token sunucuya yazılır', () async {
      final push = FakePushService(granted: true, log: log);
      await registration(push).sync();
      expect(log, ['initialize', 'register:tok-1']);
    });

    test('izin yoksa kaydedilmez, sunucudan silinir (ayarlardan '
        'kapatılmış olabilir)', () async {
      final push = FakePushService(granted: false, log: log);
      await registration(push).sync();
      expect(log, ['initialize', 'unregister:tok-1']);
    });

    test('izin yokken token da yoksa hiçbir şey çağrılmaz', () async {
      final push = FakePushService(granted: false, token: null, log: log);
      await registration(push).sync();
      expect(log.where((e) => e.contains(':')), isEmpty);
    });

    test('push yoksa (no-op) hiçbir şey yapılmaz', () async {
      final push = FakePushService(available: false, granted: true, log: log);
      await registration(push).sync();
      expect(log, isEmpty);
    });

    test('her açılışta yeniden kaydedilir (son_gorulme tazelensin)', () async {
      final push = FakePushService(granted: true, log: log);
      final reg = registration(push);
      await reg.sync();
      await reg.sync();
      expect(log.where((e) => e == 'register:tok-1'), hasLength(2));
    });

    test('ağ ve GD001 hataları yutulur', () async {
      final push = FakePushService(granted: true, log: log);
      tokens.registerFailure = const PushException(PushFailureKind.noSession);
      await registration(push).sync();
      tokens.registerFailure = Exception('ağ yok');
      await registration(push).sync();

      final denied = FakePushService(granted: false, log: log);
      tokens.unregisterFailure = Exception('ağ yok');
      await registration(denied).sync();

      push.getTokenFailure = Exception('fcm');
      await registration(push).sync();
    });

    test('token yenilenince (izinliyse) yeni token kaydedilir', () async {
      final push = FakePushService(granted: true, log: log);
      final reg = registration(push);
      await reg.sync();
      log.clear();

      push.refresh.add('tok-2');
      await Future<void>.delayed(Duration.zero);
      expect(log, ['register:tok-2']);

      push.granted = false;
      log.clear();
      push.refresh.add('tok-3');
      await Future<void>.delayed(Duration.zero);
      expect(log, isEmpty);
      reg.dispose();
    });
  });

  group('SupabaseDeviceTokenRepository', () {
    test('register: p_token ve p_platform android', () async {
      final fake = FakeSupabase((_) => jsonResponse(null));
      await SupabaseDeviceTokenRepository(fake.client).register('abc');

      final request = fake.requests.single;
      expect(request.url.path, '/rest/v1/rpc/register_device_token');
      expect(jsonDecode(request.body), {
        'p_token': 'abc',
        'p_platform': 'android',
      });
    });

    test('unregister: yalnızca p_token', () async {
      final fake = FakeSupabase((_) => jsonResponse(null));
      await SupabaseDeviceTokenRepository(fake.client).unregister('abc');

      final request = fake.requests.single;
      expect(request.url.path, '/rest/v1/rpc/unregister_device_token');
      expect(jsonDecode(request.body), {'p_token': 'abc'});
    });

    test('GD001 → noSession, 22023 → invalidParameter', () async {
      for (final (code, kind) in [
        ('GD001', PushFailureKind.noSession),
        ('22023', PushFailureKind.invalidParameter),
      ]) {
        final fake = FakeSupabase(
          (_) => jsonResponse({'code': code, 'message': 'x'}, 400),
        );
        await expectLater(
          SupabaseDeviceTokenRepository(fake.client).register('abc'),
          throwsA(isA<PushException>().having((e) => e.kind, 'kind', kind)),
        );
      }
    });
  });

  group('no-op modu', () {
    test('mock modda push servisi ve token deposu no-op', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(pushServiceProvider), isA<NoopPushService>());
      expect(
        container.read(deviceTokenRepositoryProvider),
        isA<NoopDeviceTokenRepository>(),
      );
      final push = container.read(pushServiceProvider);
      expect(push.isAvailable, isFalse);
      await container.read(pushRegistrationProvider).sync();
      expect(await push.getToken(), isNull);
    });

    test('Firebase mock modda ve testte başlatılmaz', () async {
      expect(await initFirebaseIfNeeded(), isFalse);
    });
  });

  test('kanal adları sunucudaki channel_id ile birebir', () {
    expect(NotificationChannels.all.map((c) => c.id), [
      'paket_cikti',
      'teslim_hatirlatma',
    ]);
    expect(NotificationChannels.bagPublished.name, 'Paket çıktı');
    expect(NotificationChannels.pickupReminder.name, 'Teslim hatırlatması');
    expect(NotificationChannels.byId('bilinmeyen').id, 'paket_cikti');
  });
}
