import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/crash/crash_providers.dart';
import 'package:gida_app/core/router/app_router.dart';
import 'package:gida_app/features/auth/presentation/providers/auth_providers.dart';

import '../../features/auth/fake_auth_repository.dart';
import 'fake_crash_reporter.dart';

/// Deneme hatası, anahtarlar yazıldıktan sonra ve tek sefer gönderilmeli.
class _Probe extends ConsumerWidget {
  const _Probe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(crashIdentityProvider);
    ref.watch(crashTestProvider);
    return MaterialApp.router(routerConfig: ref.watch(appRouterProvider));
  }
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  Future<FakeCrashReporter> pumpApp(
    WidgetTester tester, {
    required bool enabled,
    FakeAuthRepository? auth,
  }) async {
    final reporter = FakeCrashReporter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          crashReporterProvider.overrideWithValue(reporter),
          crashTestEnabledProvider.overrideWithValue(enabled),
          authRepositoryProvider.overrideWithValue(
            auth ?? FakeAuthRepository(user: FakeAuthRepository.signedIn),
          ),
        ],
        child: const _Probe(),
      ),
    );
    return reporter;
  }

  testWidgets('hata, app_mode ve screen yazıldıktan sonra, tek sefer gider', (
    tester,
  ) async {
    final reporter = await pumpApp(tester, enabled: true);
    // İlk karede henüz gönderilmez.
    expect(reporter.errors, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(reporter.errors, hasLength(1));
    expect(reporter.errors.single.fatal, false);
    expect(reporter.errors.single.reason, 'CRASH_TEST');
    expect(reporter.keys['app_mode'], 'musteri');
    expect(reporter.keys['screen'], isNotEmpty);
    expect(reporter.userIds, [FakeAuthRepository.signedIn.id]);
    await tester.pump(const Duration(seconds: 2));
    expect(reporter.errors, hasLength(1));
    await _finish(tester);
  });

  testWidgets('kapalıyken (release dahil) hiçbir şey gönderilmez', (
    tester,
  ) async {
    final reporter = await pumpApp(tester, enabled: false);
    await tester.pump(const Duration(seconds: 2));
    expect(reporter.errors, isEmpty);
    await _finish(tester);
  });

  testWidgets('oturum yoksa gönderilmez', (tester) async {
    final reporter = await pumpApp(
      tester,
      enabled: true,
      auth: FakeAuthRepository(),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(reporter.errors, isEmpty);
    await _finish(tester);
  });
}
