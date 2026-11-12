/// `favorites` tablosunun sütunları (RLS kullanıcıyı süzer; yine de açık).
const favoriteColumns = 'business_id, bildirim, olusturma_zamani';

/// `favorites` satırları → işletme id → bildirim açık mı. `bildirim` null ise
/// (tabloda varsayılan true) açık sayılır. Saf fonksiyon.
Map<String, bool> favoritesFromRows(List<dynamic> rows) => {
  for (final row in rows)
    (row as Map)['business_id'] as String: (row['bildirim'] as bool?) ?? true,
};
