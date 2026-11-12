import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/domain/bag_draft.dart';
import 'package:gida_app/features/business/domain/business.dart';
import 'package:gida_app/features/business/domain/business_stats.dart';
import 'package:gida_app/features/business/domain/business_validators.dart';
import 'package:gida_app/features/orders/domain/order.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';

void main() {
  group('IBAN', () {
    const valid = 'TR330006100519786457841326';

    test('TR + 24 rakam geçerli; boşluklu ve küçük harfli giriş kabul', () {
      expect(BusinessValidators.iban(valid), isNull);
      expect(
        BusinessValidators.iban('tr33 0006 1005 1978 6457 8413 26'),
        isNull,
      );
    });

    test('kaydederken boşluklar silinir, büyük harf yapılır', () {
      expect(
        BusinessValidators.normalizeIban(' tr33 0006 1005 1978 6457 8413 26 '),
        valid,
      );
      expect(
        BusinessValidators.formatIban(valid),
        'TR33 0006 1005 1978 6457 8413 26',
      );
    });

    test('geçersizler', () {
      for (final iban in [
        '',
        '   ',
        'TR33000610051978645784132', // 25 karakter
        'TR3300061005197864578413261', // 27 karakter
        'DE89370400440532013000', // başka ülke
        'TR33 0006 1005 1978 6457 8413 2A', // harf
        '330006100519786457841326TR',
      ]) {
        expect(BusinessValidators.iban(iban), isNotNull, reason: iban);
      }
    });
  });

  group('IBAN mod-97 sağlaması', () {
    const message = 'IBAN numarasını kontrol et, bir rakam yanlış olabilir.';

    test("geçerli TR IBAN'lar", () {
      for (final iban in [
        'TR330006100519786457841326',
        'TR680001000000123456789012',
        'TR200006200019400006298765',
      ]) {
        expect(BusinessValidators.hasValidIbanChecksum(iban), isTrue);
        expect(BusinessValidators.iban(iban), isNull, reason: iban);
      }
    });

    test('tek rakam hatası yakalanır', () {
      const valid = 'TR330006100519786457841326';
      for (var i = 2; i < valid.length; i++) {
        final digit = int.parse(valid[i]);
        final wrong =
            '${valid.substring(0, i)}${(digit + 1) % 10}'
            '${valid.substring(i + 1)}';
        expect(BusinessValidators.iban(wrong), message, reason: wrong);
      }
    });

    test('yan yana iki rakamın yer değiştirmesi yakalanır', () {
      expect(BusinessValidators.iban('TR330006100519786457814326'), message);
      expect(
        BusinessValidators.iban('TR33 0006 1005 1978 6457 8413 62'),
        message,
      );
    });

    test('biçim hatası sağlamadan önce bildirilir', () {
      expect(
        BusinessValidators.iban('TR12 3456'),
        'IBAN TR ile başlamalı ve 26 karakter olmalı.',
      );
    });
  });

  group('vergi kimlik no', () {
    test('10 (VKN) veya 11 (TCKN) hane', () {
      expect(BusinessValidators.taxNumber('1234567890'), isNull);
      expect(BusinessValidators.taxNumber('12345678901'), isNull);
      expect(BusinessValidators.taxNumber(' 1234567890 '), isNull);
    });

    test('geçersizler', () {
      for (final value in [
        '',
        '123456789',
        '123456789012',
        '12345a7890',
        '12345 67890',
      ]) {
        expect(BusinessValidators.taxNumber(value), isNotNull, reason: value);
      }
    });
  });

  group('paket taslağı', () {
    final now = DateTime(2026, 11, 11, 15);
    BagDraft draft({
      int quantity = 4,
      double? original = 180,
      double? price = 60,
      int startHour = 19,
      int endHour = 20,
      String description = 'Günün ekmekleri',
    }) => BagDraft(
      description: description,
      quantity: quantity,
      originalPrice: original,
      price: price,
      pickupStart: DateTime(2026, 11, 11, startHour),
      pickupEnd: DateTime(2026, 11, 11, endHour),
    );

    test('geçerli taslak; indirim yüzdesi', () {
      expect(validateBagDraft(draft(), now: now).isValid, isTrue);
      expect(draft().discountPercent, 67);
      expect(draft(price: 90).discountPercent, 50);
    });

    test('satış fiyatı normal değerden düşük olmalı', () {
      expect(validateBagDraft(draft(price: 180), now: now).price, isNotNull);
      expect(validateBagDraft(draft(price: 200), now: now).price, isNotNull);
      expect(validateBagDraft(draft(price: 179), now: now).price, isNull);
      expect(validateBagDraft(draft(price: null), now: now).price, isNotNull);
      expect(validateBagDraft(draft(price: 0), now: now).price, isNotNull);
      expect(
        validateBagDraft(draft(original: null), now: now).originalPrice,
        isNotNull,
      );
      expect(draft(price: 180).discountPercent, isNull);
    });

    test('adet en az 1; düzenlerken satılandan az olamaz', () {
      expect(
        validateBagDraft(draft(quantity: 0), now: now).quantity,
        isNotNull,
      );
      expect(validateBagDraft(draft(quantity: 1), now: now).quantity, isNull);
      expect(
        validateBagDraft(draft(quantity: 2), now: now, soldCount: 3).quantity,
        '3 paket satıldı; adet bundan az olamaz.',
      );
      expect(
        validateBagDraft(draft(quantity: 3), now: now, soldCount: 3).quantity,
        isNull,
      );
    });

    test('bitiş başlangıçtan ve şu andan sonra olmalı', () {
      expect(
        validateBagDraft(draft(startHour: 20, endHour: 20), now: now).time,
        'Bitiş saati başlangıçtan sonra olmalı.',
      );
      expect(
        validateBagDraft(draft(startHour: 20, endHour: 19), now: now).time,
        isNotNull,
      );
      expect(
        validateBagDraft(draft(startHour: 13, endHour: 14), now: now).time,
        'Bitiş saati şu andan sonra olmalı.',
      );
    });

    test('açıklama boş olamaz', () {
      expect(
        validateBagDraft(draft(description: '  '), now: now).description,
        isNotNull,
      );
    });

    test('rezervasyon ve iptal saatleri; Türkçe ekler', () {
      final d = draft();
      expect(d.reservationDeadline, DateTime(2026, 11, 11, 19, 30));
      expect(d.cancellationDeadline, DateTime(2026, 11, 11, 17));
      expect(Formatters.timeWithLocative(d.reservationDeadline), "19:30'da");
      expect(Formatters.timeWithDative(d.cancellationDeadline), "17:00'ye");
      expect(Formatters.timeWithLocative(DateTime(2026, 1, 1, 20)), "20:00'de");
      expect(
        Formatters.timeWithLocative(DateTime(2026, 1, 1, 18, 40)),
        "18:40'ta",
      );
      expect(Formatters.timeWithLocative(DateTime(2026, 1, 1, 19)), "19:00'da");
    });

    test('dünkü taslak bugüne taşınır', () {
      final yesterday = BagDraft(
        description: 'x',
        quantity: 2,
        originalPrice: 100,
        price: 40,
        pickupStart: DateTime(2026, 11, 10, 19),
        pickupEnd: DateTime(2026, 11, 10, 20, 30),
      );
      final moved = yesterday.movedTo(now);
      expect(moved.pickupStart, DateTime(2026, 11, 11, 19));
      expect(moved.pickupEnd, DateTime(2026, 11, 11, 20, 30));
    });
  });

  group('kazanç ve komisyonsuz dönem', () {
    final now = DateTime(2026, 11, 20, 12);

    Order order({
      required DateTime day,
      required OrderStatus status,
      double total = 100,
      double rate = 0,
    }) => Order(
      id: 'o',
      bagId: 'b',
      customerId: 'c',
      customerName: 'Deniz Kaya',
      businessId: 'biz',
      businessName: 'İşletme',
      category: BagCategory.firin,
      address: '',
      latitude: 0,
      longitude: 0,
      pickupStart: day,
      pickupEnd: day.add(const Duration(hours: 1)),
      quantity: 1,
      unitPrice: total,
      totalPrice: total,
      originalTotal: total * 3,
      commissionRate: rate,
      status: status,
      pickupCode: '123456',
      createdAt: day,
    );

    test('teslim ve gelmedi ayrı kalem, sipariş anındaki komisyon düşülür', () {
      final orders = [
        order(day: DateTime(2026, 11, 3), status: OrderStatus.teslimEdildi),
        order(
          day: DateTime(2026, 11, 18),
          status: OrderStatus.teslimEdildi,
          total: 200,
          rate: 0.15,
        ),
        // Gelmedi: para işletmeye ödenir, komisyon düşülür.
        order(
          day: DateTime(2026, 11, 6),
          status: OrderStatus.gelmedi,
          total: 60,
          rate: 0.15,
        ),
        // Sayılmayanlar: geçen ay, bekleyen, iptaller.
        order(day: DateTime(2026, 10, 31), status: OrderStatus.teslimEdildi),
        order(day: DateTime(2026, 11, 20), status: OrderStatus.odendi),
        order(day: DateTime(2026, 11, 5), status: OrderStatus.iptalMusteri),
        order(day: DateTime(2026, 11, 7), status: OrderStatus.iptalIsletme),
      ];
      final earnings = computeEarnings(orders, now);
      expect(earnings.month, DateTime(2026, 11));
      expect(earnings.delivered.orderCount, 2);
      expect(earnings.delivered.bagCount, 2);
      expect(earnings.delivered.gross, 300);
      expect(earnings.delivered.net, 100 + 200 * 0.85);
      expect(earnings.noShow.orderCount, 1);
      expect(earnings.noShow.gross, 60);
      expect(earnings.noShow.net, closeTo(51, 1e-9));
      expect(earnings.net, closeTo(100 + 170 + 51, 1e-9));
      expect(earnings.commission, closeTo(360 - 321, 1e-9));
      final empty = computeEarnings(const [], now);
      expect((empty.net, empty.gross), (0, 0));
    });

    Business business({DateTime? freeUntil, double rate = 0.15}) => Business(
      id: 'b',
      name: 'İşletme',
      category: BagCategory.firin,
      address: '',
      latitude: 0,
      longitude: 0,
      rating: 0,
      reviewCount: 0,
      createdAt: DateTime(2026, 11, 1),
      freeUntil: freeUntil,
      commissionRate: rate,
    );

    test('kalan gün yukarı yuvarlanır; dönem bitince 0', () {
      expect(
        business(freeUntil: DateTime(2026, 12, 8, 12)).freeDaysLeft(now),
        18,
      );
      expect(
        business(freeUntil: DateTime(2026, 12, 8, 13)).freeDaysLeft(now),
        19,
      );
      expect(
        business(freeUntil: DateTime(2026, 11, 20, 13)).freeDaysLeft(now),
        1,
      );
      expect(business(freeUntil: now).freeDaysLeft(now), 0);
      expect(business(freeUntil: DateTime(2026, 11, 1)).freeDaysLeft(now), 0);
      expect(business().freeDaysLeft(now), 0);
    });

    test('komisyonsuz dönemde siparişe 0 kopyalanır, sonra oran', () {
      final inFree = business(freeUntil: DateTime(2026, 12, 1));
      expect(inFree.effectiveCommissionRate(now), 0);
      final after = business(freeUntil: DateTime(2026, 11, 1));
      expect(after.effectiveCommissionRate(now), 0.15);
    });
  });

  test('müşteri adı: ad + soyadın baş harfi', () {
    expect(customerShortName('Deniz Kaya'), 'Deniz K.');
    expect(customerShortName('Selin Ece Yıldız'), 'Selin Y.');
    expect(customerShortName('İpek Öztürk'), 'İpek Ö.');
    expect(customerShortName('Ece'), 'Ece');
    expect(customerShortName('  '), 'Müşteri');
  });
}
