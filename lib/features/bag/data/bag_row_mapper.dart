import '../../../core/utils/turkey_time.dart';
import '../domain/bag.dart';
import '../domain/bag_category.dart';

/// `bag_listings` görünümünün sütunları (`select *` kullanılmaz). `nearby_bags`
/// / `search_bags` RPC'leri aynı sütunlara ek olarak `mesafe_m` döndürür;
/// mesafe istemcide hesaplandığı için okunmaz.
const bagListingColumns =
    'id, business_id, baslik, aciklama, normal_fiyat, satis_fiyati, adet, '
    'kalan_adet, teslim_baslangic, teslim_bitis, tarih, etiketler, '
    'olusturma_zamani, isletme_ad, isletme_adres, kategori, lat, lng, puan, '
    'degerlendirme_sayisi';

/// `bag_listing` satırı → [Bag]. Saf fonksiyon (ağ yok).
Bag bagFromRow(Map<String, dynamic> row) {
  final remaining = _int(row['kalan_adet']);
  return Bag(
    id: row['id'] as String,
    businessId: row['business_id'] as String,
    businessName: row['isletme_ad'] as String,
    description: (row['aciklama'] as String?) ?? '',
    category: BagCategory.values.byName(row['kategori'] as String),
    pickupStart: timestamptzToTurkey(row['teslim_baslangic']),
    pickupEnd: timestamptzToTurkey(row['teslim_bitis']),
    originalPrice: _double(row['normal_fiyat']),
    price: _double(row['satis_fiyati']),
    remainingCount: remaining,
    totalCount: _int(row['adet']),
    createdAt: timestamptzToTurkey(row['olusturma_zamani']),
    address: (row['isletme_adres'] as String?) ?? '',
    latitude: _double(row['lat']),
    longitude: _double(row['lng']),
    rating: _double(row['puan']),
    reviewCount: _int(row['degerlendirme_sayisi']),
    tags: [...?(row['etiketler'] as List?)?.cast<String>()],
  );
}

/// `timestamptz` (ISO 8601 metni) → Türkiye duvar saati. Ofsetsiz gelirse UTC
/// sayılır (cihaz saat dilimine bağlı kalınmaz).
DateTime timestamptzToTurkey(Object? value) {
  final text = value as String;
  final hasZone = RegExp(r'(Z|[+-]\d{2}(:?\d{2})?)$').hasMatch(text);
  return toTurkeyTime(DateTime.parse(hasZone ? text : '${text}Z'));
}

/// PostgREST `numeric`'i sayı ya da metin olarak döndürebilir; null → 0.
double _double(Object? value) => switch (value) {
  null => 0,
  num() => value.toDouble(),
  _ => double.parse(value.toString()),
};

int _int(Object? value) => switch (value) {
  null => 0,
  num() => value.toInt(),
  _ => int.parse(value.toString()),
};

double rowDouble(Object? value) => _double(value);

int rowInt(Object? value) => _int(value);
