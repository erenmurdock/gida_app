import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/router/app_router.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/config/app_config.dart';
import 'package:gida_app/core/supabase/supabase_providers.dart';
import 'package:gida_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/business/presentation/providers/app_mode_providers.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_providers.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_tap_provider.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/presentation/providers/user_providers.dart';
import 'package:gida_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/fake_auth_repository.dart';
import 'fakes.dart';

const _bagId = '3f2a9c1e-5b7d-4e8a-9c3b-1a2b3c4d5e6f';
const _orderId = '9a8b7c6d-1e2f-4a3b-8c4d-5e6f7a8b9c0d';

Map<String, String> _data(String route) => {'rota': route, 'tur': 'x'};

class _Harness {
  _Harness(this.push, {this.auth, this.users, DateTime? now})
    : now = now ?? DateTime(2026, 11, 14, 15);

  final FakePushService push;
  final FakeAuthRepository? auth;
  final MockUserRepository? users;
  DateTime now;

  Future<Widget> app() async {
    SharedPreferences.setMockInitialValues({'notif_permission_asked': true});
    final prefs = await SharedPreferences.getInstance();
    final fakeAuth = auth;
    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        mockBagRepositoryProvider.overrideWithValue(
          MockBagRepository(clock: () => now),
        ),
        pushServiceProvider.overrideWithValue(push),
        deviceTokenRepositoryProvider.overrideWithValue(
          FakeDeviceTokenRepository(),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        if (fakeAuth != null) ...[
          authRepositoryProvider.overrideWithValue(fakeAuth),
          dataSourceProvider.overrideWithValue(DataSource.supabase),
          userRepositoryProvider.overrideWithValue(
            users ?? MockUserRepository(),
          ),
        ],
      ],
      child: const GidaApp(),
    );
  }
}

String _location(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  return container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first.reset();
  });

  testWidgets('kapalıyken dokunma (getInitialMessage): rota açılır', (
    tester,
  ) async {
    final push = FakePushService(granted: true)
      ..initialTap = _data('/bag/$_bagId');
    await tester.pumpWidget(await _Harness(push).app());
    await _settle(tester);
    expect(_location(tester), '/bag/$_bagId');
  });

  testWidgets('açık uygulamada dokunma (arka plan / yerel): rota açılır', (
    tester,
  ) async {
    final push = FakePushService(granted: true);
    await tester.pumpWidget(await _Harness(push).app());
    await _settle(tester);
    expect(_location(tester), AppRoutes.discover);

    push.taps.add(_data('/order/$_orderId'));
    await _settle(tester);
    expect(_location(tester), '/order/$_orderId');
  });

  testWidgets('geçersiz rota yok sayılır', (tester) async {
    final push = FakePushService(granted: true)
      ..initialTap = _data('https://kotu.example');
    await tester.pumpWidget(await _Harness(push).app());
    await _settle(tester);
    for (final bad in ['/', '/profil', '/bag/123', '//x', '/business']) {
      push.taps.add(_data(bad));
      await _settle(tester);
    }
    expect(_location(tester), AppRoutes.discover);
    expect(_container(tester).read(pendingNotificationRouteProvider), isNull);
  });

  testWidgets('aynı bildirim kısa sürede iki kez gelirse tek yönlendirme', (
    tester,
  ) async {
    final push = FakePushService(granted: true);
    await tester.pumpWidget(await _Harness(push).app());
    await _settle(tester);

    push.taps
      ..add(_data('/bag/$_bagId'))
      ..add(_data('/bag/$_bagId'));
    await _settle(tester);
    final router = _container(tester).read(appRouterProvider);
    expect(router.routerDelegate.currentConfiguration.matches.length, 2);

    // Pencere içinde tekrar: yok sayılır; geri dönünce bir daha açılmaz.
    router.pop();
    await _settle(tester);
    push.taps.add(_data('/bag/$_bagId'));
    await _settle(tester);
    expect(_location(tester), AppRoutes.discover);
  });

  testWidgets('dedupe penceresinden sonra aynı rota yeniden açılır', (
    tester,
  ) async {
    final push = FakePushService(granted: true);
    final harness = _Harness(push);
    await tester.pumpWidget(await harness.app());
    await _settle(tester);

    push.taps.add(_data('/bag/$_bagId'));
    await _settle(tester);
    _container(tester).read(appRouterProvider).pop();
    await _settle(tester);

    harness.now = harness.now.add(notificationTapDedupeWindow * 2);
    push.taps.add(_data('/bag/$_bagId'));
    await _settle(tester);
    expect(_location(tester), '/bag/$_bagId');
  });

  testWidgets('işletme modunda müşteri moduna geçip açar', (tester) async {
    final push = FakePushService(granted: true);
    await tester.pumpWidget(await _Harness(push).app());
    await _settle(tester);
    _container(tester).read(appModeProvider.notifier).switchToBusiness('biz-1');
    await _settle(tester);
    expect(_location(tester), AppRoutes.business);

    push.taps.add(_data('/order/$_orderId'));
    await _settle(tester);
    expect(_container(tester).read(appModeProvider).isBusiness, isFalse);
    expect(_location(tester), '/order/$_orderId');
  });

  testWidgets('oturum yokken bekletilir, giriş sonrası uygulanır', (
    tester,
  ) async {
    final push = FakePushService(granted: true)
      ..initialTap = _data('/order/$_orderId');
    final auth = FakeAuthRepository();
    await tester.pumpWidget(
      await _Harness(push, auth: auth, users: phoneOnlyUserRepository()).app(),
    );
    await _settle(tester);
    expect(_location(tester), AppRoutes.login);
    expect(
      _container(tester).read(pendingNotificationRouteProvider),
      '/order/$_orderId',
    );

    await auth.verifyOtp('+905321234567', FakeAuthRepository.validCode);
    await _settle(tester);
    expect(_location(tester), '/order/$_orderId');
    expect(_container(tester).read(pendingNotificationRouteProvider), isNull);
  });

  testWidgets('ad boşken (kayıt tamamlanmamış) bekletilir', (tester) async {
    final push = FakePushService(granted: true)
      ..initialTap = _data('/bag/$_bagId');
    final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
    await tester.pumpWidget(
      await _Harness(push, auth: auth, users: newUserRepository()).app(),
    );
    await _settle(tester);
    expect(_location(tester), AppRoutes.loginName);
    expect(
      _container(tester).read(pendingNotificationRouteProvider),
      '/bag/$_bagId',
    );
  });

  testWidgets('çıkışta bekleyen rota silinir', (tester) async {
    final push = FakePushService(granted: true);
    final auth = FakeAuthRepository();
    await tester.pumpWidget(
      await _Harness(push, auth: auth, users: phoneOnlyUserRepository()).app(),
    );
    await _settle(tester);
    push.taps.add(_data('/bag/$_bagId'));
    await _settle(tester);
    expect(
      _container(tester).read(pendingNotificationRouteProvider),
      '/bag/$_bagId',
    );

    await auth.verifyOtp('+905321234567', FakeAuthRepository.validCode);
    await _settle(tester);
    await auth.signOut();
    await _settle(tester);
    expect(_container(tester).read(pendingNotificationRouteProvider), isNull);
    expect(auth.currentUser, isNull);
  });

  testWidgets('push yoksa (no-op) dokunma dinlenmez, hata yok', (tester) async {
    final push = FakePushService(available: false)
      ..initialTap = _data('/bag/$_bagId');
    await tester.pumpWidget(await _Harness(push).app());
    await _settle(tester);
    expect(_location(tester), AppRoutes.discover);
    expect(tester.takeException(), isNull);
  });
}
