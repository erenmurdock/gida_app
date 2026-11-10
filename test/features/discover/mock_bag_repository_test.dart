import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/discover/presentation/providers/discover_providers.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 10, 15);
  MockBagRepository repo() =>
      MockBagRepository(delay: Duration.zero, clock: () => fixedNow);

  group('MockBagRepository', () {
    test('6-10 adet geçerli paket döndürür', () async {
      final bags = await repo().getNearbyBags();

      expect(bags.length, inInclusiveRange(6, 10));
      expect(bags.map((b) => b.id).toSet().length, bags.length);
      for (final bag in bags) {
        expect(bag.price, lessThan(bag.originalPrice));
        expect(bag.remainingCount, greaterThanOrEqualTo(0));
        expect(bag.pickupEnd.isAfter(bag.pickupStart), isTrue);
      }
    });

    test('tryReserve yeterli adet varsa düşürür, yoksa dokunmaz', () async {
      final bags = repo();

      expect(bags.tryReserve('bag-1', 2), isTrue);
      expect((await bags.getBagById('bag-1'))!.remainingCount, 1);
      expect(bags.tryReserve('bag-1', 2), isFalse);
      expect(bags.currentBag('bag-1')!.remainingCount, 1);
      expect(bags.tryReserve('bag-8', 1), isFalse);
    });

    test('release adetleri tekrar satışa açar', () async {
      final bags = repo()..tryReserve('bag-1', 2);
      bags.release('bag-1', 2);
      final nearby = await bags.getNearbyBags();
      expect(nearby.firstWhere((b) => b.id == 'bag-1').remainingCount, 3);
    });
  });

  group('discover provider’ları', () {
    ProviderContainer makeContainer() {
      final container = ProviderContainer(
        overrides: [mockBagRepositoryProvider.overrideWithValue(repo())],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('paketler mesafeye göre sıralıdır', () async {
      final container = makeContainer();
      final bags = await container.read(nearbyBagsProvider.future);
      final distances = bags
          .map((b) => GeoPoint.moda.distanceKmTo(b.location))
          .toList();
      expect(distances, [...distances]..sort());
    });

    test('kategori seçimi listeyi süzer', () async {
      final container = makeContainer();
      await container.read(nearbyBagsProvider.future);

      container.read(selectedCategoryProvider.notifier).state =
          BagCategory.pastane;
      final filtered = container.read(filteredBagsProvider).requireValue;

      expect(filtered, isNotEmpty);
      expect(filtered.every((b) => b.category == BagCategory.pastane), isTrue);
    });

    test('"Az önce eklendi" en yeni 3 paketi verir', () async {
      final container = makeContainer();
      await container.read(nearbyBagsProvider.future);

      final recent = container.read(recentBagsProvider).requireValue;

      expect(recent, hasLength(3));
      expect(recent.first.businessName, 'Caferağa Lokantası');
    });
  });
}
