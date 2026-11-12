import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/business/data/mock_business_bag_repository.dart';
import 'package:gida_app/features/business/data/mock_business_order_repository.dart';
import 'package:gida_app/features/business/data/mock_business_repository.dart';
import 'package:gida_app/features/business/domain/bag_draft.dart';
import 'package:gida_app/features/business/domain/bag_write_exception.dart';
import 'package:gida_app/features/business/domain/business_application.dart';
import 'package:gida_app/features/business/domain/business_member.dart';
import 'package:gida_app/features/business/presentation/providers/business_panel_providers.dart';
import 'package:gida_app/features/business/presentation/widgets/panel/earnings_card.dart';
import 'package:gida_app/features/business/domain/business_earnings.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';

/// Mock, sunucu (7a) kurallarıyla aynı davranır.
void main() {
  const application = BusinessApplication(
    name: 'Göztepe Fırını',
    category: BagCategory.firin,
    address: 'Göztepe, Kadıköy',
    location: GeoPoint(40.9775, 29.0625),
    ownerName: 'Ali Veli',
    taxNumber: '1234567890',
    iban: 'TR330006100519786457841326',
  );

  group('onay', () {
    test('komisyon oranını sıfırlamaz (şema varsayılanı %15)', () async {
      final repo = MockBusinessRepository(
        delay: Duration.zero,
        approvalDelay: Duration.zero,
        seedMemberships: false,
        clock: () => DateTime(2026, 11, 12, 15),
      );
      final applied = await repo.apply('user-1', application);
      expect(applied.commissionRate, 0.15);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(repo.currentBusiness(applied.id)!.commissionRate, 0.15);
    });

    test(
      '31 Ocak onayı: ücretsiz dönem 28 Şubat\'ta biter (3 Mart değil)',
      () async {
        final repo = MockBusinessRepository(
          delay: Duration.zero,
          approvalDelay: Duration.zero,
          seedMemberships: false,
          clock: () => DateTime(2027, 1, 31, 10, 30),
        );
        final applied = await repo.apply('user-1', application);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(
          repo.currentBusiness(applied.id)!.freeUntil,
          DateTime(2027, 2, 28, 10, 30),
        );
      },
    );

    test('getMyBusiness rolü verir', () async {
      final repo = MockBusinessRepository(delay: Duration.zero);
      final my = await repo.getMyBusiness('biz-1');
      expect(my!.role, BusinessRole.sahip);
      expect(await repo.getMyBusiness('biz-2'), isNull);
    });
  });

  group('kazanç (mock)', () {
    test('gelmedi kalemi de sayılır', () async {
      final now = DateTime(2026, 11, 12, 15);
      final bags = MockBagRepository(delay: Duration.zero, clock: () => now);
      final orders = MockOrderRepository(
        bags: bags,
        delay: Duration.zero,
        clock: () => now,
      );
      final repo = MockBusinessOrderRepository(
        orders: orders,
        delay: Duration.zero,
      );
      final earnings = await repo.getEarnings('biz-1', DateTime(2026, 11));
      final expected = orders.ordersOfBusiness('biz-1');
      expect(
        earnings.delivered.orderCount,
        expected.where((o) => o.status.dbValue == 'teslim_edildi').length,
      );
      expect(
        earnings.noShow.orderCount,
        expected.where((o) => o.status.dbValue == 'gelmedi').length,
      );
      expect(earnings.net, greaterThan(0));
    });
  });

  group('satış sonrası kilit (mock)', () {
    test(
      'fiyat/saat değişemez (GB011), adet ve açıklama değişebilir',
      () async {
        final day = DateTime(2026, 11, 12);
        DateTime clock() => day.add(const Duration(hours: 15));
        final businesses = MockBusinessRepository(
          delay: Duration.zero,
          clock: clock,
        );
        final bags = MockBagRepository(
          delay: Duration.zero,
          clock: clock,
          businessLookup: businesses.currentBusiness,
        );
        final repo = MockBusinessBagRepository(
          bags: bags,
          delay: Duration.zero,
          clock: clock,
        );
        final bag = (await repo.getTodayBag('biz-1'))!;
        expect(bag.soldCount, greaterThan(0));
        final draft = BagDraft.fromBag(bag);

        await expectLater(
          repo.updateBag(bag.id, draft.copyWith(price: () => bag.price - 1)),
          throwsA(isA<BagLockedAfterSaleException>()),
        );
        await expectLater(
          repo.updateBag(
            bag.id,
            draft.copyWith(
              pickupEnd: bag.pickupEnd.add(const Duration(hours: 1)),
            ),
          ),
          throwsA(isA<BagLockedAfterSaleException>()),
        );
        final ok = await repo.updateBag(
          bag.id,
          draft.copyWith(
            description: 'Yeni açıklama',
            quantity: bag.totalCount + 1,
          ),
        );
        expect(ok.description, 'Yeni açıklama');
        expect(ok.totalCount, bag.totalCount + 1);
      },
    );
  });

  group('panelde rol farkı', () {
    Future<bool> isOwner(MyBusiness? membership) async {
      final container = ProviderContainer(
        overrides: [
          activeBusinessIdProvider.overrideWithValue('biz-1'),
          activeMembershipProvider.overrideWith((ref) async => membership),
        ],
      );
      addTearDown(container.dispose);
      await container.read(activeMembershipProvider.future);
      return container.read(isBusinessOwnerProvider);
    }

    test('yalnızca sahip kazancı görür; çalışan ve üyesiz görmez', () async {
      final business = MockBusinessRepository(delay: Duration.zero)
          .currentBusiness('biz-1')!;
      expect(
        await isOwner(MyBusiness(business: business, role: BusinessRole.sahip)),
        isTrue,
      );
      expect(
        await isOwner(
          MyBusiness(business: business, role: BusinessRole.calisan),
        ),
        isFalse,
      );
      expect(await isOwner(null), isFalse);
    });

    testWidgets('EarningsCard: iki kalem ayrı gösterilir', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EarningsCard(
              earnings: BusinessEarnings(
                month: DateTime(2026, 11),
                delivered: const EarningsLine(
                  orderCount: 1,
                  bagCount: 1,
                  gross: 100,
                  net: 85,
                ),
                noShow: const EarningsLine(
                  orderCount: 1,
                  bagCount: 1,
                  gross: 60,
                  net: 51,
                ),
              ),
              freeDaysLeft: 0,
              commissionRate: 0.15,
            ),
          ),
        ),
      );
      expect(find.text('Bu ay kazancın'), findsOneWidget);
      expect(find.textContaining('Teslim:'), findsOneWidget);
      expect(find.textContaining('Gelmedi:'), findsOneWidget);
      expect(find.text('Komisyon %15'), findsOneWidget);
    });
  });
}
