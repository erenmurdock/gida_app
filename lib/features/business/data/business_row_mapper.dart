import '../../bag/data/bag_row_mapper.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/business.dart';

/// `business_listings` görünümünün sütunları (`select *` kullanılmaz).
/// Komisyon, ücretsiz dönem ve IBAN/vergi no bu görünümde YOKTUR.
const businessListingColumns =
    'id, ad, adres, kategori, lat, lng, puan, degerlendirme_sayisi, '
    'olusturma_zamani';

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
