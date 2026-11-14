import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/discover/presentation/widgets/favorite_button.dart';
import 'package:gida_app/features/business/data/mock_businesses.dart';
import 'package:gida_app/features/favorites/data/mock_favorites_repository.dart';
import 'package:gida_app/features/favorites/domain/favorite_business.dart';
import 'package:gida_app/features/favorites/presentation/providers/favorites_providers.dart';
import 'package:gida_app/features/favorites/presentation/widgets/bag_availability_box.dart';
import 'package:gida_app/features/favorites/presentation/widgets/favorite_business_card.dart';
import 'package:gida_app/main.dart';

final _today = DateTime.now();
DateTime _at(int h, [int m = 0]) =>
    DateTime(_today.year, _today.month, _today.day, h, m);

Widget _app({Set<String> favorites = const {}}) {
  DateTime clock() => _at(15);
  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(clock),
      mockBagRepositoryProvider.overrideWithValue(
        MockBagRepository(clock: clock),
      ),
      favoritesRepositoryProvider.overrideWithValue(
        MockFavoritesRepository(initialFavorites: favorites),
      ),
    ],
    child: const GidaApp(),
  );
}

Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

Future<void> _openFavoritesTab(WidgetTester tester) async {
  await _load(tester);
  await tester.tap(find.text('Favoriler'));
  await _load(tester);
}

void main() {
  group('MockFavoritesRepository', () {
    test('ekle/çıkar, bildirim varsayılan açık', () async {
      final repo = MockFavoritesRepository(delay: Duration.zero);

      expect(await repo.getFavoriteBusinessIds(), isEmpty);
      expect(await repo.toggleFavorite('biz-1'), isTrue);
      expect(await repo.getFavoriteBusinessIds(), {'biz-1'});
      expect(await repo.getNotify('biz-1'), isTrue);

      await repo.setNotify('biz-1', false);
      expect(await repo.getNotify('biz-1'), isFalse);

      expect(await repo.toggleFavorite('biz-1'), isFalse);
      expect(await repo.getFavoriteBusinessIds(), isEmpty);
      expect(await repo.getNotify('biz-1'), isFalse);

      // Geri alınınca eski tercih korunur.
      await repo.toggleFavorite('biz-1');
      expect(await repo.getNotify('biz-1'), isFalse);
    });

    test('favoride olmayan işletmenin bildirimi değiştirilemez', () async {
      final repo = MockFavoritesRepository(delay: Duration.zero);
      await repo.setNotify('biz-2', true);
      expect(await repo.getNotify('biz-2'), isFalse);
    });
  });

  group('mock işletme verisi', () {
    final bags = MockBagRepository(delay: Duration.zero, clock: () => _at(15));

    test('her paket bir işletmeye bağlı, işletme bilgileri aynı', () async {
      for (final bag in await bags.getNearbyBags()) {
        final business = mockBusinessById(bag.businessId);
        expect(bag.businessName, business.name);
        expect(bag.category, business.category);
        expect(bag.address, business.address);
        expect(bag.rating, business.rating);
      }
    });

    test('Moda Fırını\'nın iki paketi var, Simitçi\'nin hiç yok', () async {
      final all = await bags.getNearbyBags();
      expect(all.where((b) => b.businessId == 'biz-1'), hasLength(2));
      expect(all.where((b) => b.businessId == 'biz-9'), isEmpty);
      expect(mockBusinessById('biz-9').name, 'Kadıköy Simitçisi');
    });

    test('mesafe kullanıcı konumundan hesaplanır', () {
      expect(
        Formatters.distance(
          GeoPoint.moda.distanceKmTo(mockBusinessById('biz-1').location),
        ),
        Formatters.distance(0.4),
      );
    });
  });

  group('FavoriteBusiness', () {
    final bags = MockBagRepository(delay: Duration.zero, clock: () => _at(15));

    FavoriteBusiness item(String businessId, List<Bag> todayBags) =>
        FavoriteBusiness(
          business: mockBusinessById(businessId),
          todayBags: todayBags,
          distanceKm: 1,
          notify: true,
        );

    Bag bag(String id) => bags.currentBag(id)!;

    test('sıralama: paketi olanlar teslim saatine göre, sonra tükenen, '
        'en altta paketsiz', () {
      final sorted = FavoriteBusiness.sorted([
        item('biz-9', const []), // paket yok
        item('biz-8', [bag('bag-8')]), // tükendi
        item('biz-3', [bag('bag-3')]), // 20:30
        item('biz-6', [bag('bag-6')]), // 17:00
        item('biz-1', [bag('bag-9'), bag('bag-1')]), // 19:00 ve 20:00
      ]);
      expect(sorted.map((i) => i.business.id), [
        'biz-6',
        'biz-1',
        'biz-3',
        'biz-8',
        'biz-9',
      ]);
    });

    test('kutu metni ve en yakın paket', () {
      final moda = item('biz-1', [bag('bag-9'), bag('bag-1')]);
      expect(moda.nextBag!.id, 'bag-1');
      expect(BagAvailabilityBox.labelFor(moda), 'Bugün 5 paket var');
      expect(
        BagAvailabilityBox.labelFor(item('biz-2', [bag('bag-2')])),
        'Son 1 paket',
      );
      final soldOut = item('biz-8', [bag('bag-8')]);
      expect(soldOut.isSoldOut, isTrue);
      expect(BagAvailabilityBox.labelFor(soldOut), 'Bugünkü paketler tükendi');
    });
  });

  group('ekran', () {
    setUp(() {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.views.first
        ..physicalSize = const Size(390, 1200)
        ..devicePixelRatio = 1;
    });
    tearDown(() {
      TestWidgetsFlutterBinding.instance.platformDispatcher.views.first.reset();
    });

    testWidgets('boş durum ve "Paketleri keşfet"', (tester) async {
      await tester.pumpWidget(_app());
      await _openFavoritesTab(tester);

      expect(find.text('Henüz favorin yok'), findsOneWidget);
      expect(
        find.text(
          'Sevdiğin fırın ve restoranları kalple işaretle, paket çıkınca '
          'ilk sen haberdar ol.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Paketleri keşfet'));
      await _load(tester);
      expect(find.text('Bugün neyi kurtarıyoruz?'), findsOneWidget);
    });

    testWidgets('Keşfet\'ten ekleme işletme bazlı; detaydan çıkarma', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      await _load(tester);

      // Moda Fırını'nın iki paketi listenin başında; birinin kalbine basınca
      // ikisi birden dolar.
      expect(find.byIcon(Icons.favorite), findsNothing);
      await tester.tap(find.byType(FavoriteButton).first);
      await tester.pump();
      expect(find.byIcon(Icons.favorite), findsNWidgets(2));

      await tester.tap(find.text('Favoriler'));
      await _load(tester);
      expect(
        find.text('1 işletme · paket çıkınca sana haber veririz'),
        findsOneWidget,
      );
      expect(find.text('Bugün 5 paket var'), findsOneWidget);
      expect(find.text('19:00–20:00'), findsOneWidget);
      expect(find.text(Formatters.price(60)), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Karta dokununca en yakın teslim saatli paket açılır.
      await tester.tap(find.text('Moda Fırını'));
      await _load(tester);
      expect(find.text('Bugün 19:00–20:00'), findsOneWidget);
      await tester.tap(find.byTooltip('Favorilerden çıkar'));
      await tester.pump();
      expect(find.byTooltip('Favorilere ekle'), findsOneWidget);
      await tester.tap(find.byTooltip('Geri'));
      await _load(tester);

      expect(find.text('Henüz favorin yok'), findsOneWidget);
    });

    testWidgets('sıralama, durumlar, bildirim anahtarı', (tester) async {
      await tester.pumpWidget(
        _app(favorites: {'biz-9', 'biz-8', 'biz-2', 'biz-1'}),
      );
      await _openFavoritesTab(tester);

      expect(
        find.text('4 işletme · paket çıkınca sana haber veririz'),
        findsOneWidget,
      );
      final names = [
        'Moda Fırını',
        'Bahariye Pastanesi',
        'Moda Manav & Market',
        'Kadıköy Simitçisi',
      ];
      final tops = [for (final n in names) tester.getTopLeft(find.text(n)).dy];
      expect(tops, [...tops]..sort());

      expect(find.text('Son 1 paket'), findsOneWidget);
      expect(find.text('Bugünkü paketler tükendi'), findsOneWidget);
      final soldOutOpacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text('Moda Manav & Market'),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(soldOutOpacity.opacity, lessThan(1));

      // Paketsiz işletme: bildirim anahtarı açık başlar, kart dokunulmaz.
      expect(find.text('Bugün paket yok'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

      await tester.tap(find.text('Kadıköy Simitçisi'));
      await _load(tester);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Favorilerim'), findsOneWidget);
    });

    testWidgets('zil düğmesi işletme bazlı bildirimi açıp kapatır', (
      tester,
    ) async {
      // biz-1 paketli (switch yok), biz-9 paketsiz (switch var).
      await tester.pumpWidget(_app(favorites: {'biz-1', 'biz-9'}));
      await _openFavoritesTab(tester);

      Finder bellOf(String name, String tooltip) => find.descendant(
        of: find.ancestor(
          of: find.text(name),
          matching: find.byType(FavoriteBusinessCard),
        ),
        matching: find.byTooltip(tooltip),
      );

      // Paketli kartta da zil var; 44px dokunma alanı.
      final bell = bellOf('Moda Fırını', 'Paket çıkınca bildirimi kapat');
      expect(bell, findsOneWidget);
      expect(tester.getSize(bell), const Size(44, 44));
      expect(find.byIcon(Icons.notifications_active), findsNWidgets(2));

      await tester.tap(bell);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        bellOf('Moda Fırını', 'Paket çıkınca bildirimi aç'),
        findsOneWidget,
      );
      // Yalnızca o işletme değişti; paketsiz kartın zili ve anahtarı açık.
      expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

      // Paketsiz kartta zil, anahtarla aynı durumu paylaşır.
      await tester.tap(
        bellOf('Kadıköy Simitçisi', 'Paket çıkınca bildirimi kapat'),
      );
      await tester.pump();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

      // Tekrar aç.
      await tester.tap(bellOf('Moda Fırını', 'Paket çıkınca bildirimi aç'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        bellOf('Moda Fırını', 'Paket çıkınca bildirimi kapat'),
        findsOneWidget,
      );
      await _load(tester);
    });

    testWidgets('kalple çıkarılır, "Geri al" geri getirir', (tester) async {
      await tester.pumpWidget(_app(favorites: {'biz-2', 'biz-9'}));
      await _openFavoritesTab(tester);

      final heart = find.descendant(
        of: find.ancestor(
          of: find.text('Bahariye Pastanesi'),
          matching: find.byType(Material),
        ),
        matching: find.byTooltip('Favorilerden çıkar'),
      );
      await tester.tap(heart.first);
      await tester.pump();

      expect(find.text('Bahariye Pastanesi'), findsNothing);
      expect(find.text('Favorilerden çıkarıldı'), findsOneWidget);
      expect(
        find.text('1 işletme · paket çıkınca sana haber veririz'),
        findsOneWidget,
      );

      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Geri al'));
      await tester.pump();
      expect(find.text('Bahariye Pastanesi'), findsOneWidget);
      expect(
        find.text('2 işletme · paket çıkınca sana haber veririz'),
        findsOneWidget,
      );
      await _load(tester);
    });
  });
}
