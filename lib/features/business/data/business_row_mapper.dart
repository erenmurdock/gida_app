import '../../bag/data/bag_row_mapper.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/business.dart';
import '../domain/business_member.dart';

/// `business_listings` görünümünün sütunları (`select *` kullanılmaz).
/// Komisyon, ücretsiz dönem ve IBAN/vergi no bu görünümde YOKTUR.
const businessListingColumns =
    'id, ad, adres, kategori, lat, lng, puan, degerlendirme_sayisi, '
    'olusturma_zamani';

/// `my_businesses` satırı → üyelik + işletme. Sahibe özel alanlar
/// (`commission_rate`, `free_until`, `yetkili_ad`, `vergi_no`, `iban`)
/// çalışanda null gelir: komisyon 0, ücretsiz dönem ve özel alanlar null
/// kalır; arayüz rolü bilerek bunları göstermez. Saf fonksiyon.
MyBusiness myBusinessFromRow(Map<String, dynamic> row) {
  final rate = row['commission_rate'];
  final freeUntil = row['free_until'];
  return MyBusiness(
    role: BusinessRole.values.firstWhere((r) => r.dbValue == row['rol']),
    business: Business(
      id: row['id'] as String,
      name: row['ad'] as String,
      category: BagCategory.values.byName(row['kategori'] as String),
      address: (row['adres'] as String?) ?? '',
      latitude: rowDouble(row['lat']),
      longitude: rowDouble(row['lng']),
      rating: rowDouble(row['puan']),
      reviewCount: rowInt(row['degerlendirme_sayisi']),
      createdAt: timestamptzToTurkey(row['olusturma_zamani']),
      status: BusinessStatus.values.firstWhere(
        (s) => s.dbValue == row['durum'],
      ),
      commissionRate: rate == null ? 0 : rowDouble(rate),
      freeUntil: freeUntil == null ? null : timestamptzToTurkey(freeUntil),
      ownerName: row['yetkili_ad'] as String?,
      taxNumber: row['vergi_no'] as String?,
      iban: row['iban'] as String?,
    ),
  );
}

/// `business_listings` satırı → müşteri tarafı [Business] (yalnızca onaylı
/// işletmeler görünümde olduğundan durum `onaylandi`). Saf fonksiyon.
Business businessFromRow(Map<String, dynamic> row) => Business(
  id: row['id'] as String,
  name: row['ad'] as String,
  category: BagCategory.values.byName(row['kategori'] as String),
  address: (row['adres'] as String?) ?? '',
  latitude: rowDouble(row['lat']),
  longitude: rowDouble(row['lng']),
  rating: rowDouble(row['puan']),
  reviewCount: rowInt(row['degerlendirme_sayisi']),
  createdAt: timestamptzToTurkey(row['olusturma_zamani']),
);
