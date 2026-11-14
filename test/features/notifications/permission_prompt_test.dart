import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/router/app_router.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/discover/presentation/widgets/favorite_button.dart';
import 'package:gida_app/features/favorites/data/mock_favorites_repository.dart';
import 'package:gida_app/features/favorites/presentation/providers/favorites_providers.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_providers.dart';
import 'package:gida_app/features/orders/presentation/widgets/pay_button.dart';
import 'package:gida_app/main.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final _today = DateTime.now();
DateTime _at(int h, [int m = 0]) =>
    DateTime(_today.year, _today.month, _today.day, h, m);

const _asked = 'notif_permission_asked';
const _sheetTitle = 'Paketleri kaçırma';

Future<Widget> _app({
  required FakePushService push,
  required FakeDeviceTokenRepository tokens,
  bool asked = false,
}) async {
  SharedPreferences.setMockInitialValues({if (asked) _asked: true});
  final prefs = await SharedPreferences.getInstance();
  final now = _at(15);
  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(() => now),
      mockBagRepositoryProvider.overrideWithValue(
        MockBagRepository(clock: () => now),
      ),
      favoritesRepositoryProvider.overrideWithValue(
        MockFavoritesRepository(delay: Duration.zero),
      ),
      pushServiceProvider.overrideWithValue(push),
      deviceTokenRepositoryProvider.overrideWithValue(tokens),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: const GidaApp(),
  );
}

Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

Future<void> _tapHeart(WidgetTester tester) async {
  await tester.tap(find.byType(FavoriteButton).first);
  await _load(tester);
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

  group('favori', () {
    testWidgets('ilk favori açıklamayı gösterir; kabulde sistem izni istenir '
        've token kaydedilir; ikinci favoride sorulmaz', (tester) async {
      final log = <String>[];
      final push = FakePushService(log: log);
      final tokens = FakeDeviceTokenRepository(log: log);
      await tester.pumpWidget(await _app(push: push, tokens: tokens));
      await _load(tester);
      // Açılışta izin yok → sunucuda token kalmasın diye silme denenir.
      expect(log, contains('unregister:tok-1'));
      log.clear();

      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsOneWidget);
      expect(push.requestCalls, 0);

      await tester.tap(find.text('Bildirimleri aç'));
      await _load(tester);
      expect(find.text(_sheetTitle), findsNothing);
      expect(push.requestCalls, 1);
      expect(log, contains('register:tok-1'));
      expect((await SharedPreferences.getInstance()).getBool(_asked), isTrue);

      // Çıkar, tekrar ekle: bir daha sorulmaz.
      await _tapHeart(tester);
      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsNothing);
      expect(push.requestCalls, 1);
    });

    testWidgets('"Şimdi değil" sonrası bir daha sorulmaz, izin istenmez', (
      tester,
    ) async {
      final push = FakePushService();
      final tokens = FakeDeviceTokenRepository();
      await tester.pumpWidget(await _app(push: push, tokens: tokens));
      await _load(tester);

      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsOneWidget);
      await tester.tap(find.text('Şimdi değil'));
      await _load(tester);
      expect(push.requestCalls, 0);

      await _tapHeart(tester); // çıkar
      await _tapHeart(tester); // yeniden ekle
      expect(find.text(_sheetTitle), findsNothing);
      expect(push.requestCalls, 0);
    });

    testWidgets('sistem izni reddedilirse token kaydedilmez, tekrar sorulmaz', (
      tester,
    ) async {
      final log = <String>[];
      final push = FakePushService(grantOnRequest: false, log: log);
      final tokens = FakeDeviceTokenRepository(log: log);
      await tester.pumpWidget(await _app(push: push, tokens: tokens));
      await _load(tester);
      log.clear();

      await _tapHeart(tester);
      await tester.tap(find.text('Bildirimleri aç'));
      await _load(tester);
      expect(push.requestCalls, 1);
      expect(log.where((e) => e.startsWith('register')), isEmpty);

      await _tapHeart(tester);
      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsNothing);
      expect(push.requestCalls, 1);
    });

    testWidgets('daha önce soruldu (kalıcı bayrak) → sormaz', (tester) async {
      final push = FakePushService();
      await tester.pumpWidget(
        await _app(
          push: push,
          tokens: FakeDeviceTokenRepository(),
          asked: true,
        ),
      );
      await _load(tester);
      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsNothing);
      expect(push.requestCalls, 0);
    });

    testWidgets('izin zaten verilmişse sormaz', (tester) async {
      final push = FakePushService(granted: true);
      await tester.pumpWidget(
        await _app(push: push, tokens: FakeDeviceTokenRepository()),
      );
      await _load(tester);
      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsNothing);
      expect(push.requestCalls, 0);
    });

    testWidgets('mock modda (push yok) hiçbir şey sorulmaz, favori çalışır', (
      tester,
    ) async {
      // Varsayılan: Noop push, SharedPreferences ezilmemiş.
      final now = _at(15);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => now),
            mockBagRepositoryProvider.overrideWithValue(
              MockBagRepository(clock: () => now),
            ),
            favoritesRepositoryProvider.overrideWithValue(
              MockFavoritesRepository(delay: Duration.zero),
            ),
          ],
          child: const GidaApp(),
        ),
      );
      await _load(tester);
      await _tapHeart(tester);
      expect(find.text(_sheetTitle), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('ilk sipariş: onay ekranı açılınca sorar; ikinci siparişte '
      'sormaz', (tester) async {
    final push = FakePushService();
    await tester.pumpWidget(
      await _app(push: push, tokens: FakeDeviceTokenRepository()),
    );
    await _load(tester);

    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .push(AppRoutes.bag('bag-1'));
    await tester.pump();
    await _load(tester);
    await tester.tap(find.text('Rezerve et ve öde'));
    await tester.pumpAndSettle();
    final pay = find.byType(PayButton);
    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 300));
    await _load(tester);

    expect(find.text('Paketin ayrıldı!'), findsOneWidget);
    expect(find.text(_sheetTitle), findsOneWidget);
    await tester.tap(find.text('Şimdi değil'));
    await _load(tester);
    expect(find.text(_sheetTitle), findsNothing);
    expect(push.requestCalls, 0);

    // Aynı sipariş ekranı yeniden açılsa da sorulmaz.
    GoRouter.of(tester.element(find.text('Paketin ayrıldı!')))
        .go(AppRoutes.discover);
    await _load(tester);
    expect(find.text(_sheetTitle), findsNothing);
  });
}
