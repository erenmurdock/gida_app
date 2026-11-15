import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/crash/crash_providers.dart';
import 'package:gida_app/core/crash/crash_reporter.dart';
import 'package:gida_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:gida_app/features/business/presentation/providers/app_mode_providers.dart';

import '../../features/auth/fake_auth_repository.dart';
import 'fake_crash_reporter.dart';

void main() {
  late FakeCrashReporter reporter;
  late FakeAuthRepository auth;
  late ProviderContainer container;

  setUp(() {
    reporter = FakeCrashReporter();
    auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
    container = ProviderContainer(
      overrides: [
        crashReporterProvider.overrideWithValue(reporter),
        authRepositoryProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    container.read(crashIdentityProvider);
  });

  test('girişliyken yalnızca kullanıcı uuid ve mod yazılır', () {
    expect(reporter.userIds, [FakeAuthRepository.signedIn.id]);
    expect(reporter.keys['app_mode'], 'musteri');
    final all = [...reporter.userIds, ...reporter.keys.values].join(' ');
    expect(all.contains(FakeAuthRepository.signedIn.phone), false);
  });

  test('mod değişince anahtar güncellenir', () {
    container.read(appModeProvider.notifier).switchToBusiness('biz-1');
    expect(reporter.keys['app_mode'], 'isletme');
    container.read(appModeProvider.notifier).switchToCustomer();
    expect(reporter.keys['app_mode'], 'musteri');
  });

  test('çıkışta tanımlayıcı temizlenir', () async {
    final before = reporter.clearCalls;
    await auth.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(reporter.clearCalls, before + 1);
  });

  test('varsayılan (mock/test) raporlayıcı no-op', () {
    final c = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(c.dispose);
    expect(c.read(crashReporterProvider), isA<NoopCrashReporter>());
    expect(() => c.read(crashIdentityProvider), returnsNormally);
  });
}
