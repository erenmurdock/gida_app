import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/data/business_bag_repository.dart';
import 'package:gida_app/features/business/data/mock_business_bag_repository.dart';
import 'package:gida_app/features/business/data/mock_business_repository.dart';
import 'package:gida_app/features/business/domain/bag_draft.dart';
import 'package:gida_app/features/business/domain/business.dart';
import 'package:gida_app/features/business/domain/business_application.dart';
import 'package:gida_app/features/business/domain/business_member.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';

void main() {
  final day = DateTime(2026, 11, 11);
  DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));
  final now = at(15);
  DateTime clock() => now;

  const application = BusinessApplication(
    name: 'Göztepe Fırını',
    category: BagCategory.firin,
    address: 'Göztepe, Kadıköy',
    location: GeoPoint(40.9775, 29.0625),
    ownerName: 'Ali Veli',
    taxNumber: '1234567890',
    iban: 'TR330006100519786457841326',
  );

  BagDraft draft({int quantity = 4, double price = 60}) => BagDraft(
    description: 'Günün ekmekleri',
    quantity: quantity,
    originalPrice: 180,
    price: price,
    pickupStart: at(19),
    pickupEnd: at(20),
  );

  group('MockBusinessRepository', () {
    test('mock kullanıcı Moda Fırını\'nın sahibi', () async {
      final repo = MockBusinessRepository(delay: Duration.zero, clock: clock);
      final mine = await repo.getMyBusinesses('user-1');
      expect(mine, hasLength(1));
      expect(mine.single.business.name, 'Moda Fırını');
      expect(mine.single.role, BusinessRole.sahip);
      expect(mine.single.business.freeDaysLeft(now), greaterThan(0));
      expect(await repo.getMyBusinesses('baska'), isEmpty);
    });

    test(
      'başvuru: beklemede → kısa süre sonra onaylandi, ücretsiz 1 ay',
      () async {
        final repo = MockBusinessRepository(
          delay: Duration.zero,
          approvalDelay: const Duration(milliseconds: 20),
          seedMemberships: false,
          clock: clock,
        );
        final emitted = <List<MyBusiness>>[];
        final subscription = repo
            .watchMyBusinesses('user-1')
            .listen(emitted.add);
        addTearDown(subscription.cancel);

        final applied = await repo.apply('user-1', application);
        expect(applied.status, BusinessStatus.beklemede);
        expect(applied.iban, application.iban);
        // Müşteriler onaylanmamış işletmeyi göremez.
        expect(await repo.getBusinessById(applied.id), isNull);
        expect(emitted.last.single.role, BusinessRole.sahip);
        expect(emitted.last.single.business.status, BusinessStatus.beklemede);

        await Future<void>.delayed(const Duration(milliseconds: 60));
        final approved = repo.currentBusiness(applied.id)!;
        expect(approved.status, BusinessStatus.onaylandi);
        // Sunucu gibi: onay oranı değiştirmez (şema varsayılanı %15).
        expect(approved.commissionRate, Business.defaultCommissionRate);
        // Onay anı + 1 ay (mock saati sabit 15:00).
        expect(approved.freeUntil, DateTime(2026, 12, 11, 15));
        expect(emitted.last.single.business.isApproved, isTrue);
        expect(await repo.getBusinessById(applied.id), isNotNull);
      },
    );
  });

  group('MockBusinessBagRepository (müşteriyle ortak veri)', () {
    late MockBusinessRepository businesses;
    late MockBagRepository bags;
    late MockBusinessBagRepository businessBags;

    setUp(() {
      businesses = MockBusinessRepository(delay: Duration.zero, clock: clock);
      bags = MockBagRepository(
        delay: Duration.zero,
        clock: clock,
        businessLookup: businesses.currentBusiness,
      );
      businessBags = MockBusinessBagRepository(
        bags: bags,
        delay: Duration.zero,
        clock: clock,
      );
    });

    test(
      'Moda Fırını\'nın bugünkü paketi: 5 açıldı, 2 satıldı, 3 kaldı',
      () async {
        final bag = (await businessBags.getTodayBag('biz-1'))!;
        expect(bag.id, 'bag-1');
        expect((bag.totalCount, bag.soldCount, bag.remainingCount), (5, 2, 3));
      },
    );

    test('paket açınca müşteri tarafında (Keşfet) görünür', () async {
      // Kadıköy Simitçisi'nin bugün paketi yok.
      expect(await businessBags.getTodayBag('biz-9'), isNull);
      final bag = await businessBags.publishBag('biz-9', draft());

      final nearby = await bags.getNearbyBags();
      final shown = nearby.singleWhere((b) => b.id == bag.id);
      expect(shown.businessName, 'Kadıköy Simitçisi');
      expect(shown.remainingCount, 4);
      expect(shown.canReserve(now), isTrue);
      expect((await businessBags.getTodayBag('biz-9'))!.id, bag.id);

      // Aynı gün ikinci paket açılamaz; adet artırılır.
      expect(() => businessBags.publishBag('biz-9', draft()), throwsStateError);
    });

    test(
      'yeni onaylanan işletmenin paketi işletme bilgisiyle görünür',
      () async {
        final fresh = MockBusinessRepository(
          delay: Duration.zero,
          approvalDelay: Duration.zero,
          clock: clock,
        );
        final freshBags = MockBagRepository(
          delay: Duration.zero,
          clock: clock,
          businessLookup: fresh.currentBusiness,
        );
        final business = await fresh.apply('user-1', application);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await MockBusinessBagRepository(
          bags: freshBags,
          delay: Duration.zero,
          clock: clock,
        ).publishBag(business.id, draft());

        final shown = (await freshBags.getNearbyBags()).singleWhere(
          (b) => b.businessId == business.id,
        );
        expect(shown.businessName, 'Göztepe Fırını');
        expect(shown.location, application.location);
      },
    );

    test('adet satılandan aşağı düşürülemez', () async {
      // bag-1: 2 satıldı.
      await expectLater(
        businessBags.updateBag('bag-1', draft(quantity: 1)),
        throwsA(
          isA<BagDraftException>().having(
            (e) => e.errors.quantity,
            'quantity',
            isNotNull,
          ),
        ),
      );
      final updated = await businessBags.updateBag('bag-1', draft(quantity: 2));
      expect((updated.totalCount, updated.remainingCount), (2, 0));
      expect(bags.currentBag('bag-1')!.isSoldOut, isTrue);
    });

    test('fiyat doğrulaması repository\'de de uygulanır', () async {
      await expectLater(
        businessBags.publishBag('biz-9', draft(price: 180)),
        throwsA(isA<BagDraftException>()),
      );
      expect(await businessBags.getTodayBag('biz-9'), isNull);
    });

    test('adet ekleme kalanı da artırır, Keşfet\'e yansır', () async {
      final updated = await businessBags.addQuantity('bag-1', 2);
      expect(
        (updated.totalCount, updated.soldCount, updated.remainingCount),
        (7, 2, 5),
      );
      expect((await bags.getBagById('bag-1'))!.remainingCount, 5);
    });

    test('dünkü paketi kopyala: bilgiler aynı, saatler bugün', () async {
      final copy = (await businessBags.copyYesterday('biz-1'))!;
      expect(copy.pickupStart, at(19));
      expect(copy.pickupEnd, at(20));
      expect(copy.price, 60);
      expect(copy.description, contains('ekmek'));
      expect(await businessBags.copyYesterday('biz-9'), isNull);
    });
  });

  group('MockOrderRepository: müşteri ve işletme görünümü', () {
    test(
      'müşteri yalnızca kendi siparişlerini görür, işletme hepsini',
      () async {
        final bags = MockBagRepository(delay: Duration.zero, clock: clock);
        final orders = MockOrderRepository(
          bags: bags,
          delay: Duration.zero,
          clock: clock,
        );
        final mine = [
          ...await orders.getActiveOrders(),
          ...await orders.getPastOrders(),
        ];
        expect(mine.every((o) => o.customerId == 'user-1'), isTrue);
        expect(await orders.getOrderById('order-biz1-1'), isNull);

        final business = orders.ordersOfBusiness('biz-1');
        final today = business.where((o) => o.bagId == 'bag-1').toList();
        expect(today.map((o) => o.customerName), [
          'Mert Aksoy',
          'Selin Yıldız',
        ]);
        expect(today.map((o) => o.status), [
          OrderStatus.odendi,
          OrderStatus.teslimEdildi,
        ]);

        // Başka müşterilerin siparişleri kişi başı sınırı etkilemez.
        final order = await orders.createOrder('bag-1', 2);
        expect(order.customerName, 'Deniz Kaya');
        expect(orders.ordersOfBusiness('biz-1'), contains(order));
      },
    );
  });
}
