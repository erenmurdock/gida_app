import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/notifications/data/notifying_auth_repository.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_providers.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/presentation/providers/user_providers.dart';

import '../auth/fake_auth_repository.dart';
import 'fakes.dart';

/// Asıl çıkışı ortak günlüğe yazan sahte oturum kaynağı.
class _LoggingAuth extends FakeAuthRepository {
  _LoggingAuth(this.log) : super(user: FakeAuthRepository.signedIn);

  final List<String> log;

  @override
  Future<void> signOut() {
    log.add('signOut');
    return super.signOut();
  }
}

void main() {
  late List<String> log;
  late FakePushService push;
  late FakeDeviceTokenRepository tokens;
  late _LoggingAuth inner;
  late NotifyingAuthRepository auth;

  setUp(() {
    log = [];
    push = FakePushService(log: log);
    tokens = FakeDeviceTokenRepository(log: log);
    inner = _LoggingAuth(log);
    auth = NotifyingAuthRepository(inner, push, tokens);
  });

  group('çıkış sırası', () {
    test(
      'önce sunucudan token silinir, sonra FCM token, sonra çıkış',
      () async {
        await auth.signOut();
        expect(log, ['unregister:tok-1', 'deleteToken', 'signOut']);
      },
    );

    test('unregister hata verse de çıkış tamamlanır', () async {
      tokens.unregisterFailure = Exception('ağ yok');
      await auth.signOut();
      expect(log, ['unregister:tok-1', 'deleteToken', 'signOut']);
      expect(inner.signOutCalls, 1);
    });

    test('FCM token silme hata verse de çıkış tamamlanır', () async {
      push.deleteTokenFailure = Exception('fcm');
      await auth.signOut();
      expect(log, ['unregister:tok-1', 'deleteToken', 'signOut']);
    });

    test('token alınamazsa unregister atlanır, çıkış yine yapılır', () async {
      push.getTokenFailure = Exception('fcm');
      await auth.signOut();
      expect(log, ['deleteToken', 'signOut']);

      log.clear();
      push.getTokenFailure = null;
      push.token = null;
      await auth.signOut();
      expect(log, ['deleteToken', 'signOut']);
    });

    test('diğer işlemler asıl repository\'ye devredilir', () async {
      await auth.sendOtp('+905321234567');
      expect(inner.sentTo, ['+905321234567']);
      expect(auth.currentUser, FakeAuthRepository.signedIn);
    });
  });

  test('hesap silmede yalnızca yerel FCM token silinir', () async {
    final container = ProviderContainer(
      overrides: [
        pushServiceProvider.overrideWithValue(push),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(currentUserProvider.future);
    await container.read(currentUserProvider.notifier).deleteAccount();

    expect(log, ['deleteToken']);
    expect(container.read(currentUserProvider).value, isNull);
  });

  test('hesap silmede FCM token silme hatası yutulur', () async {
    push.deleteTokenFailure = Exception('fcm');
    final container = ProviderContainer(
      overrides: [
        pushServiceProvider.overrideWithValue(push),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(currentUserProvider.future);
    await container.read(currentUserProvider.notifier).deleteAccount();
    expect(container.read(currentUserProvider).value, isNull);
  });
}
