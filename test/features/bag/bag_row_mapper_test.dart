import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/bag/data/bag_row_mapper.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';

Map<String, dynamic> _row({Map<String, dynamic> override = const {}}) => {
  'id': '00000000-0000-4000-8000-000000000101',
  'business_id': '00000000-0000-4000-8000-000000000001',
  'baslik': 'Fırın paketi',
  'aciklama': 'Günün ekmekleri',
  'normal_fiyat': 180,
  'satis_fiyati': '60.00',
  'adet': 5,
  'kalan_adet': 3,
  'teslim_baslangic': '2026-11-11T16:00:00+00:00',
  'teslim_bitis': '2026-11-11T17:00:00+00:00',
  'tarih': '2026-11-11',
  'etiketler': ['vejetaryen'],
  'olusturma_zamani': '2026-11-11T13:25:30.123456+00:00',
  'isletme_ad': 'Moda Fırını',
  'isletme_adres': 'Moda Caddesi, Kadıköy',
  'kategori': 'firin',
  'lat': 40.985,
  'lng': 29.027,
  'puan': '4.70',
  'degerlendirme_sayisi': 128,
  ...override,
};

void main() {
  group('bagFromRow', () {
    test('alanları eşler (numeric sayı ve metin olarak gelebilir)', () {
      final bag = bagFromRow(_row());
      expect(bag.id, '00000000-0000-4000-8000-000000000101');
      expect(bag.businessId, '00000000-0000-4000-8000-000000000001');
      expect(bag.businessName, 'Moda Fırını');
      expect(bag.address, 'Moda Caddesi, Kadıköy');
      expect(bag.description, 'Günün ekmekleri');
      expect(bag.category, BagCategory.firin);
      expect(bag.originalPrice, 180.0);
      expect(bag.price, 60.0);
      expect(bag.totalCount, 5);
      expect(bag.remainingCount, 3);
      expect(bag.soldCount, 2);
      expect(bag.tags, ['vejetaryen']);
      expect(bag.latitude, 40.985);
      expect(bag.longitude, 29.027);
      expect(bag.rating, 4.7);
      expect(bag.reviewCount, 128);
    });

    test('timestamptz Türkiye duvar saatine çevrilir (UTC+3)', () {
      final bag = bagFromRow(_row());
      expect(bag.pickupStart, DateTime(2026, 11, 11, 19));
      expect(bag.pickupEnd, DateTime(2026, 11, 11, 20));
      expect(bag.createdAt, DateTime(2026, 11, 11, 16, 25, 30, 123, 456));
      expect(bag.pickupStart.isUtc, isFalse);
    });

    test('gece yarısını aşan an ertesi güne taşar', () {
      final bag = bagFromRow(
        _row(
          override: {
            'teslim_baslangic': '2026-11-11T21:30:00+00:00',
            'teslim_bitis': '2026-11-11T22:30:00Z',
          },
        ),
      );
      expect(bag.pickupStart, DateTime(2026, 11, 12, 0, 30));
      expect(bag.pickupEnd, DateTime(2026, 11, 12, 1, 30));
    });

    test('ofset farklı gelse de aynı anı Türkiye saatine çevirir', () {
      final bag = bagFromRow(
        _row(override: {'teslim_baslangic': '2026-11-11T19:00:00+03:00'}),
      );
      expect(bag.pickupStart, DateTime(2026, 11, 11, 19));
    });

    test('ofsetsiz zaman UTC sayılır', () {
      expect(
        timestamptzToTurkey('2026-11-11T16:00:00'),
        DateTime(2026, 11, 11, 19),
      );
    });

    test('puan/etiket/açıklama yoksa varsayılanlar', () {
      final bag = bagFromRow(
        _row(
          override: {
            'puan': null,
            'degerlendirme_sayisi': null,
            'etiketler': null,
            'aciklama': null,
          },
        ),
      );
      expect(bag.rating, 0);
      expect(bag.reviewCount, 0);
      expect(bag.tags, isEmpty);
      expect(bag.description, '');
    });

    test('tükenmiş paket: kalan 0', () {
      final bag = bagFromRow(_row(override: {'kalan_adet': 0}));
      expect(bag.isSoldOut, isTrue);
      expect(bag.totalCount, 5);
    });

    test('bilinmeyen kategori hata verir', () {
      expect(
        () => bagFromRow(_row(override: {'kategori': 'bilinmeyen'})),
        throwsArgumentError,
      );
    });

    test('her kategori eşlenir', () {
      for (final c in BagCategory.values) {
        expect(bagFromRow(_row(override: {'kategori': c.name})).category, c);
      }
    });

    test('sütun listesi select * değil ve mesafe içermez', () {
      expect(bagListingColumns, isNot(contains('*')));
      expect(bagListingColumns, isNot(contains('mesafe_m')));
    });
  });
}
