import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/domain/bag.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/bag/presentation/widgets/business_avatar.dart';
import 'package:gida_app/features/bag/presentation/widgets/cancellation_note.dart';

Bag _bag({required DateTime start, required DateTime end, int remaining = 3}) =>
    Bag(
      id: 'x',
      businessId: 'biz-x',
      businessName: 'Moda Fırını',
      description: '',
      category: BagCategory.firin,
      pickupStart: start,
      pickupEnd: end,
      distanceKm: 0.4,
      originalPrice: 180,
      price: 60,
      remainingCount: remaining,
      createdAt: start,
      address: '',
      latitude: 0,
      longitude: 0,
      rating: 4.7,
      reviewCount: 128,
    );

void main() {
  final day = DateTime(2026, 11, 10);
  DateTime at(int h, [int m = 0]) => day.add(Duration(hours: h, minutes: m));

  group('Bag iş kuralları', () {
    final bag = _bag(start: at(19), end: at(20));

    test('ücretsiz iptal teslim başlangıcından 2 saat öncesine kadar', () {
      expect(bag.cancellationDeadline, at(17));
      expect(bag.canCancelForFree(at(16, 59)), isTrue);
      expect(bag.canCancelForFree(at(17)), isFalse);
    });

    test('rezervasyon teslim bitişinden 30 dk öncesine kadar açık', () {
      expect(bag.reservationDeadline, at(19, 30));
      expect(bag.canReserve(at(19, 29)), isTrue);
      expect(bag.canReserve(at(19, 30)), isFalse);
    });

    test('tükenmiş paket rezerve edilemez', () {
      final soldOut = _bag(start: at(19), end: at(20), remaining: 0);
      expect(soldOut.isSoldOut, isTrue);
      expect(soldOut.canReserve(at(10)), isFalse);
    });

    test('iptal notu metni', () {
      expect(
        CancellationNote.textFor(bag, at(15)),
        "Bugün 17:00'ye kadar ücretsiz iptal",
      );
      expect(
        CancellationNote.textFor(bag, at(18)),
        'Ücretsiz iptal süresi doldu',
      );
    });
  });

  group('Formatters', () {
    test('saate doğru Türkçe ek gelir', () {
      final cases = {
        at(17): "17:00'ye",
        at(19): "19:00'a",
        at(18): "18:00'e",
        at(20): "20:00'ye",
        at(16): "16:00'ya",
        at(10): "10:00'a",
        at(12): "12:00'ye",
        at(0): "00:00'a",
        at(18, 30): "18:30'a",
        at(18, 45): "18:45'e",
        at(18, 50): "18:50'ye",
      };
      cases.forEach((time, expected) {
        expect(Formatters.timeWithDative(time), expected);
      });
    });

    test('gün etiketi', () {
      expect(Formatters.dayLabel(at(17), at(9)), 'Bugün');
      expect(Formatters.dayLabel(at(30), at(9)), 'Yarın');
      expect(Formatters.dayLabel(at(-2), at(9)), 'Dün');
    });

    test('puan ve fiyat', () {
      expect(Formatters.rating(4.7), '4,7');
      expect(Formatters.price(60), '60 ₺');
    });
  });

  test('işletme baş harfleri', () {
    expect(BusinessAvatar.initialsOf('Moda Fırını'), 'MF');
    expect(BusinessAvatar.initialsOf('Moda Manav & Market'), 'MM');
    expect(BusinessAvatar.initialsOf('ıhlamur isimli'), 'Iİ');
  });

  group('MockBagRepository.getBagById', () {
    final repo = MockBagRepository(delay: Duration.zero, clock: () => at(15));

    test('var olan paketi döndürür', () async {
      final bag = await repo.getBagById('bag-1');
      expect(bag?.businessName, 'Moda Fırını');
      expect(bag?.address, 'Moda Caddesi, Kadıköy');
      expect(bag?.rating, 4.7);
      expect(bag?.reviewCount, 128);
    });

    test('olmayan paket için null döndürür', () async {
      expect(await repo.getBagById('yok'), isNull);
    });
  });
}
