import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/domain/bag_sale_status.dart';
import 'package:gida_app/features/business/presentation/providers/app_mode_providers.dart';
import 'package:gida_app/features/business/presentation/widgets/panel/today_bag_card.dart';
import 'package:gida_app/main.dart';

class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

void main() {
  final day = DateTime(2026, 11, 11);
  DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));

  /// Teslim 19:00–20:00 → rezervasyon 19:30'da kapanır.
  Bag bag({int remaining = 3}) => Bag(
    id: 'bag-1',
    businessId: 'biz-1',
    businessName: 'Moda Fırını',
    description: 'Günün ekmekleri',
    category: BagCategory.firin,
    pickupStart: at(19),
    pickupEnd: at(20),
    originalPrice: 180,
    price: 60,
    remainingCount: remaining,
    totalCount: 5,
    createdAt: at(9),
    address: 'Moda',
    latitude: 0,
    longitude: 0,
    rating: 4.7,
    reviewCount: 1,
  );

  group('bagSaleStatus', () {
    test('teslimden önce ve teslim sırasında (19:30\'a kadar) Yayında', () {
      for (final now in [at(0), at(11, 18), at(18, 59), at(19), at(19, 29)]) {
        expect(
          bagSaleStatus(bag(), now),
          BagSaleStatus.yayinda,
          reason: '$now',
        );
      }
    });

    test('rezervasyon kapandıktan sonra (19:30–20:00) Rezervasyon kapandı', () {
      for (final now in [at(19, 30), at(19, 59)]) {
        expect(
          bagSaleStatus(bag(), now),
          BagSaleStatus.rezervasyonKapandi,
          reason: '$now',
        );
      }
    });

    test('teslim bittikten sonra Bitti', () {
      for (final now in [at(20), at(23, 59), at(24 + 11, 18)]) {
        expect(bagSaleStatus(bag(), now), BagSaleStatus.bitti, reason: '$now');
      }
    });

    test('hepsi satıldıysa Tükendi; teslim bitince Bitti', () {
      expect(
        bagSaleStatus(bag(remaining: 0), at(11, 18)),
        BagSaleStatus.tukendi,
      );
      expect(
        bagSaleStatus(bag(remaining: 0), at(19, 45)),
        BagSaleStatus.tukendi,
      );
      expect(bagSaleStatus(bag(remaining: 0), at(20)), BagSaleStatus.bitti);
    });
  });

  group('TodayBagCard etiketi', () {
    Future<void> pumpCard(WidgetTester tester, Bag bag, DateTime now) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: TodayBagCard(
                  bag: bag,
                  now: now,
                  onEdit: () {},
                  onAddQuantity: () {},
                ),
              ),
            ),
          ),
        );

    for (final (name, remaining, now, label) in [
      ('11:18', 3, at(11, 18), 'Yayında'),
      ('19:40', 3, at(19, 40), 'Rezervasyon kapandı'),
      ('20:05', 3, at(20, 5), 'Bitti'),
      ('tükendi 15:00', 0, at(15), 'Tükendi'),
    ]) {
      testWidgets('$name → $label', (tester) async {
        await pumpCard(tester, bag(remaining: remaining), now);
        expect(find.text(label), findsOneWidget);
        for (final other in BagSaleStatus.values.map((s) => s.label)) {
          if (other != label) expect(find.text(other), findsNothing);
        }
      });
    }
  });

  testWidgets(
    'gece açık kalan panel: ertesi gün 11:18\'de bugünkü paket "Yayında"',
    (tester) async {
      // Hata: panel dün 20:40'ta açıktı; gün değişince önbellekteki dünkü
      // paket "Bitti" görünüyordu. Artık gün değişince yeniden okunur ve
      // durum dakikada bir güncellenir.
      var now = at(20, 40).subtract(const Duration(days: 1));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => now),
            mockBagRepositoryProvider.overrideWith(
              (ref) => MockBagRepository(clock: () => now),
            ),
            locationServiceProvider.overrideWithValue(_NoLocation()),
          ],
          child: const GidaApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      ProviderScope.containerOf(tester.element(find.byType(GidaApp)))
          .read(appModeProvider.notifier)
          .switchToBusiness('biz-1');
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('Bitti'), findsOneWidget); // dün 20:40: doğru

      now = at(11, 18); // ertesi sabah, uygulama hiç kapanmadı
      await tester.pump(const Duration(minutes: 1)); // dakika saati tıkladı
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('Yayında'), findsOneWidget);
      expect(find.text('Bitti'), findsNothing);
      expect(find.text('Bugünkü paket · 19:00–20:00'), findsOneWidget);

      // Saat ilerledikçe durum kendiliğinden değişir.
      now = at(19, 31);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Rezervasyon kapandı'), findsOneWidget);
      now = at(20, 1);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Bitti'), findsOneWidget);
    },
  );
}
