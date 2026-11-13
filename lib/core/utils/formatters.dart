import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'turkey_time.dart';

/// Arayüzde gösterilen sayı ve saat biçimleri (Türkçe).
abstract final class Formatters {
  static const _locale = 'tr_TR';
  static final _priceWhole = NumberFormat('#,##0', _locale);
  static final _priceDecimal = NumberFormat('#,##0.00', _locale);
  static final _distance = NumberFormat('0.0', _locale);
  static final _compact = NumberFormat('0.#', _locale);
  static final _time = DateFormat('HH:mm');
  static final _dayMonth = _turkishDateFormat('d MMMM');
  static final _dayMonthYear = _turkishDateFormat('d MMMM y');
  static final _monthYear = _turkishDateFormat('MMMM y');

  /// Türkçe ay adları için yerel veri gerekir. `main` bunu bekleyerek yükler;
  /// testler gibi `main`'siz çalışmalar için burada da yüklenir (yerel veri
  /// eşzamanlı yüklendiği için beklemek gerekmez).
  static DateFormat _turkishDateFormat(String pattern) {
    initializeDateFormatting(_locale);
    return DateFormat(pattern, _locale);
  }

  /// 60 → "60 ₺", 59.9 → "59,90 ₺".
  /// Sayı ile ₺ arasında bölünmeyen boşluk (NBSP) kullanılır.
  static String price(double value) {
    final isWhole = value == value.roundToDouble();
    final formatted = (isWhole ? _priceWhole : _priceDecimal).format(value);
    return '$formatted ₺';
  }

  /// 0.4 → "0,4 km".
  static String distance(double km) => '${_distance.format(km)} km';

  /// Filtre sınırı: 2 → "2 km", 0.5 → "0,5 km".
  static String distanceLimit(double km) => '${_compact.format(km)} km';

  /// "19:00".
  static String time(DateTime time) => _time.format(time);

  /// "19:00–20:00".
  static String timeRange(DateTime start, DateTime end) =>
      '${_time.format(start)}–${_time.format(end)}';

  /// Bugünse "Bugün 19:00–20:00", değilse yalnızca saat aralığı.
  static String pickupWindow(DateTime start, DateTime end, {DateTime? now}) {
    final today = now ?? turkeyNow();
    final isToday =
        start.year == today.year &&
        start.month == today.month &&
        start.day == today.day;
    final range = timeRange(start, end);
    return isToday ? 'Bugün $range' : range;
  }

  /// "482913" → "482 913" (teslim kodu, okunması kolay olsun diye ikiye bölünür).
  static String pickupCode(String code) =>
      code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

  /// 4.7 → "4,7".
  static String rating(double value) => _distance.format(value);

  /// "Bugün", "Yarın", "Dün" ya da "12.11".
  static String dayLabel(DateTime date, DateTime now) {
    final day = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    return switch (day.difference(today).inDays) {
      0 => 'Bugün',
      1 => 'Yarın',
      -1 => 'Dün',
      _ => DateFormat('dd.MM').format(date),
    };
  }

  /// Geçmiş sipariş tarihi: "Bugün", "Dün", "3 Kasım"; başka yıldaysa
  /// "3 Kasım 2025".
  static String orderDate(DateTime date, DateTime now) {
    final day = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    return switch (day.difference(today).inDays) {
      0 => 'Bugün',
      -1 => 'Dün',
      _ when date.year == now.year => _dayMonth.format(date),
      _ => _dayMonthYear.format(date),
    };
  }

  /// Teslim başlangıcına kalan süre: "2 sa 15 dk sonra", "45 dk sonra",
  /// "2 sa sonra"; başladıysa "Şimdi teslim alabilirsin". Dakika yukarı
  /// yuvarlanır, "0 dk" hiç görünmez.
  static String pickupCountdown(DateTime start, DateTime now) {
    if (!now.isBefore(start)) return 'Şimdi teslim alabilirsin';
    final minutes = (start.difference(now).inSeconds / 60).ceil();
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '$rest dk sonra';
    if (rest == 0) return '$hours sa sonra';
    return '$hours sa $rest dk sonra';
  }

  /// Üyelik başlangıcı: "Ekim 2026'dan beri üye", "Mart 2027'den beri üye".
  static String memberSince(DateTime date) =>
      "${_monthYear.format(date)}'${_ablativeSuffix(date.year)} beri üye";

  /// Sayının okunuşunun son kelimesine göre ayrılma hâli eki:
  /// 2026 (altı) → "dan", 2027 (yedi) → "den", 2030 (otuz) → "dan",
  /// 2040 (kırk) → "tan", 2100 (yüz) → "den", 2000 (bin) → "den".
  static String _ablativeSuffix(int n) {
    final unit = n % 10;
    if (unit != 0) {
      // bir, iki, üç, dört, beş, altı, yedi, sekiz, dokuz
      const units = [
        '', 'den', 'den', 'ten', 'ten', 'ten', 'dan', 'den', 'den', 'dan', //
      ];
      return units[unit];
    }
    final ten = n % 100 ~/ 10;
    if (ten != 0) {
      // on, yirmi, otuz, kırk, elli, altmış, yetmiş, seksen, doksan
      const tens = [
        '', 'dan', 'den', 'dan', 'tan', 'den', 'tan', 'ten', 'den', 'dan', //
      ];
      return tens[ten];
    }
    return 'den'; // yüz, bin
  }

  /// Saate Türkçe yönelme hâli eki ekler: "17:00'ye", "19:00'a", "18:30'a".
  static String timeWithDative(DateTime time) {
    final spoken = time.minute == 0 ? time.hour : time.minute;
    return "${_time.format(time)}'${_dativeSuffix(spoken)}";
  }

  /// Saate Türkçe bulunma hâli eki ekler: "19:30'da", "20:00'de",
  /// "18:40'ta".
  static String timeWithLocative(DateTime time) {
    final spoken = time.minute == 0 ? time.hour : time.minute;
    return "${_time.format(time)}'${_locativeSuffix(spoken)}";
  }

  /// Saate Türkçe ayrılma hâli eki ekler: "19:30'dan", "20:00'den",
  /// "18:40'tan".
  static String timeWithAblative(DateTime time) {
    final spoken = time.minute == 0 ? time.hour : time.minute;
    // sıfır → "sıfırdan"; _ablativeSuffix(0) yüz/bin kuralına düşerdi.
    final suffix = spoken == 0 ? 'dan' : _ablativeSuffix(spoken);
    return "${_time.format(time)}'$suffix";
  }

  /// Sayının okunuşunun son kelimesine göre bulunma eki (0–59 arası).
  static String _locativeSuffix(int n) {
    if (n == 0) return 'da'; // sıfır
    final unit = n % 10;
    if (unit != 0) {
      // bir, iki, üç, dört, beş, altı, yedi, sekiz, dokuz
      const units = ['', 'de', 'de', 'te', 'te', 'te', 'da', 'de', 'de', 'da'];
      return units[unit];
    }
    // on, yirmi, otuz, kırk, elli
    const tens = ['', 'da', 'de', 'da', 'ta', 'de'];
    return tens[n ~/ 10];
  }

  /// Sayının okunuşunun son kelimesine göre ek (0–59 arası).
  static String _dativeSuffix(int n) {
    if (n == 0) return 'a'; // sıfır
    final unit = n % 10;
    if (unit != 0) {
      // bir, iki, üç, dört, beş, altı, yedi, sekiz, dokuz
      const units = ['', 'e', 'ye', 'e', 'e', 'e', 'ya', 'ye', 'e', 'a'];
      return units[unit];
    }
    // on, yirmi, otuz, kırk, elli
    const tens = ['', 'a', 'ye', 'a', 'a', 'ye'];
    return tens[n ~/ 10];
  }
}
