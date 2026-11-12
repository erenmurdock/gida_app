/// Uygulamanın saati: Türkiye saati (UTC+3, 2016'dan beri yaz saati yok).
///
/// Paket teslim saatleri işletmenin bulunduğu yerin saatidir; cihazın saat
/// dilimi farklı olsa bile (yurt dışı, UTC'de çalışan emülatör) "19:00" her
/// yerde 19:00 görünmelidir. Bu yüzden uygulama içindeki tüm zamanlar
/// "Türkiye duvar saati" olarak tutulur: alanları (saat, dakika...) Türkiye
/// saatini gösteren, yerel bayraklı `DateTime` değerleri. Karşılaştırmalar
/// yalnızca bu değerler arasında yapılır; `DateTime.now()` doğrudan
/// kullanılmaz (bkz. `clockProvider`).
///
/// Supabase'e geçişte `timestamptz` değerleri [toTurkeyTime] ile çevrilir,
/// sunucuya gönderirken [fromTurkeyTime] ile UTC'ye döndürülür.
library;

const turkeyUtcOffset = Duration(hours: 3);

/// Şu an, Türkiye saatiyle.
DateTime turkeyNow() => toTurkeyTime(DateTime.now());

/// Bir anı (UTC veya yerel) Türkiye duvar saatine çevirir.
DateTime toTurkeyTime(DateTime instant) {
  final t = instant.toUtc().add(turkeyUtcOffset);
  return DateTime(
    t.year,
    t.month,
    t.day,
    t.hour,
    t.minute,
    t.second,
    t.millisecond,
    t.microsecond,
  );
}

/// [date]'e [months] ay ekler; gün hedef ayda yoksa ayın son gününe
/// sıkıştırılır (31 Oca + 1 ay = 28 Şub). Postgres `+ interval '1 month'` ile
/// aynı kural; `DateTime(y, m + 1, d)` ise taşar (31 Oca → 3 Mar). Saat ve
/// dakika korunur.
DateTime addMonths(DateTime date, int months) {
  final index = date.year * 12 + (date.month - 1) + months;
  final year = index ~/ 12;
  final month = index % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(
    year,
    month,
    date.day > lastDay ? lastDay : date.day,
    date.hour,
    date.minute,
    date.second,
    date.millisecond,
    date.microsecond,
  );
}

/// Türkiye duvar saatini gerçek ana (UTC) çevirir.
DateTime fromTurkeyTime(DateTime turkeyWallTime) => DateTime.utc(
  turkeyWallTime.year,
  turkeyWallTime.month,
  turkeyWallTime.day,
  turkeyWallTime.hour,
  turkeyWallTime.minute,
  turkeyWallTime.second,
  turkeyWallTime.millisecond,
  turkeyWallTime.microsecond,
).subtract(turkeyUtcOffset);
