import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/discover/presentation/providers/discover_providers.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 10, 15);
  MockBagRepository repo({bool hasActiveOrder = true}) => MockBagRepository(
    delay: Duration.zero,
    clock: () => fixedNow,
    hasActiveOrder: hasActiveOrder,
  );

  group('MockBagRepository', () {
    test('6-8 adet geçerli paket döndürür', () async {
      final bags = await repo().getNearbyBags();

      expect(bags.length, inInclusiveRange(6, 8));
      expect(bags.map((b) => b.id).toSet().length, bags.length);
      for (final bag in bags) {
        expect(bag.price, lessThan(bag.originalPrice));
        expect(bag.remainingCount, greaterThanOrEqualTo(0));
        expect(bag.pickupEnd.isAfter(bag.pickupStart), isTrue);
      }
    });

    test('aktif sipariş döndürür, kapalıysa null', () async {
      expect(await repo().getActiveOrder(), isNotNull);
      expect(await repo(hasActiveOrder: false).getActiveOrder(), isNull);
    });
  });

  group('discover provider’ları', () {
    ProviderContainer makeContainer() {
      final container = ProviderContainer(
        overrides: [bagRepositoryProvider.overrideWithValue(repo())],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('paketler mesafeye göre sıralıdır', () async {
      final container = makeContainer();
      final bags = await container.read(nearbyBagsProvider.future);
      final distances = bags.map((b) => b.distanceKm).toList();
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
