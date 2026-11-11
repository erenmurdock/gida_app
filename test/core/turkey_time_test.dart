import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/core/utils/turkey_time.dart';

void main() {
  test('UTC an Türkiye duvar saatine çevrilir (UTC+3)', () {
    final t = toTurkeyTime(DateTime.utc(2026, 11, 11, 8, 18));
    expect((t.year, t.month, t.day, t.hour, t.minute), (2026, 11, 11, 11, 18));
    expect(t.isUtc, isFalse);
    expect(Formatters.time(t), '11:18');
  });

  test('gece yarısını geçince tarih de değişir', () {
    final t = toTurkeyTime(DateTime.utc(2026, 12, 31, 22, 30));
    expect((t.year, t.month, t.day, t.hour), (2027, 1, 1, 1));
  });

  test('yaz/kış farkı yok (Türkiye 2016\'dan beri sabit UTC+3)', () {
    expect(toTurkeyTime(DateTime.utc(2026, 7, 1, 16)).hour, 19);
    expect(toTurkeyTime(DateTime.utc(2026, 1, 1, 16)).hour, 19);
  });

  test('geri çevirme aynı anı verir', () {
    final instant = DateTime.utc(2026, 11, 11, 16, 5);
    expect(fromTurkeyTime(toTurkeyTime(instant)), instant);
    expect(
      fromTurkeyTime(DateTime(2026, 11, 11, 19)),
      DateTime.utc(2026, 11, 11, 16),
    );
  });

  test('turkeyNow cihazın saat diliminden bağımsız', () {
    final expected = DateTime.now().toUtc().add(turkeyUtcOffset);
    final now = turkeyNow();
    expect(now.hour, expected.hour);
    expect(now.day, expected.day);
  });
}
