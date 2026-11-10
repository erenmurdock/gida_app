import 'package:intl/intl.dart';

/// Arayüzde gösterilen sayı ve saat biçimleri (Türkçe).
abstract final class Formatters {
  static const _locale = 'tr_TR';
  static final _priceWhole = NumberFormat('#,##0', _locale);
  static final _priceDecimal = NumberFormat('#,##0.00', _locale);
  static final _distance = NumberFormat('0.0', _locale);
  static final _time = DateFormat('HH:mm');

  /// 60 → "60 ₺", 59.9 → "59,90 ₺".
  /// Sayı ile ₺ arasında bölünmeyen boşluk (NBSP) kullanılır.
  static String price(double value) {
    final isWhole = value == value.roundToDouble();
    final formatted = (isWhole ? _priceWhole : _priceDecimal).format(value);
    return '$formatted ₺';
  }

  /// 0.4 → "0,4 km".
  static String distance(double km) => '${_distance.format(km)} km';

  /// "19:00–20:00".
  static String timeRange(DateTime start, DateTime end) =>
      '${_time.format(start)}–${_time.format(end)}';

  /// Bugünse "Bugün 19:00–20:00", değilse yalnızca saat aralığı.
  static String pickupWindow(DateTime start, DateTime end, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final isToday =
        start.year == today.year &&
        start.month == today.month &&
        start.day == today.day;
    final range = timeRange(start, end);
    return isToday ? 'Bugün $range' : range;
  }
}
