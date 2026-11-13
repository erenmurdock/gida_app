import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/data/business_row_mapper.dart';
import 'package:gida_app/features/business/domain/business.dart';

void main() {
  test('business_listings satırı → Business', () {
    final business = businessFromRow({
      'id': '00000000-0000-4000-8000-000000000001',
      'ad': 'Moda Fırını',
      'adres': 'Moda Caddesi, Kadıköy',
      'kategori': 'pastane',
      'lat': 40.985,
      'lng': 29.027,
      'puan': 4.7,
      'degerlendirme_sayisi': 128,
      'olusturma_zamani': '2026-10-01T21:30:00+00:00',
    });
    expect(business.name, 'Moda Fırını');
    expect(business.category, BagCategory.pastane);
    expect(business.rating, 4.7);
    expect(business.reviewCount, 128);
    expect(business.latitude, 40.985);
    expect(business.status, BusinessStatus.onaylandi);
    // 21:30 UTC → ertesi gün 00:30 Türkiye saati.
    expect(business.createdAt, DateTime(2026, 10, 2, 0, 30));
    expect(business.iban, isNull);
    expect(business.taxNumber, isNull);
  });

  test('puan yoksa 0', () {
    final business = businessFromRow({
      'id': 'x',
      'ad': 'Yeni',
      'adres': null,
      'kategori': 'kafe',
      'lat': 1,
      'lng': 2,
      'puan': null,
      'degerlendirme_sayisi': null,
      'olusturma_zamani': '2026-10-01T00:00:00Z',
    });
    expect(business.rating, 0);
    expect(business.reviewCount, 0);
    expect(business.address, '');
  });

  test('sütun listesi gizli alan ve select * içermez', () {
    expect(businessListingColumns, isNot(contains('*')));
    for (final hidden in ['commission_rate', 'free_until', 'onay_zamani']) {
      expect(businessListingColumns, isNot(contains(hidden)));
    }
  });
}
