import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/notifications/domain/notification_route.dart';

const _id = '3f2a9c1e-5b7d-4e8a-9c3b-1a2b3c4d5e6f';

void main() {
  group('safeNotificationRoute', () {
    test('geçerli paket ve sipariş rotaları geçer', () {
      expect(safeNotificationRoute('/bag/$_id'), '/bag/$_id');
      expect(safeNotificationRoute('/order/$_id'), '/order/$_id');
    });

    test('büyük harfli uuid küçük harfe çevrilir', () {
      expect(safeNotificationRoute('/bag/${_id.toUpperCase()}'), '/bag/$_id');
    });

    test('beyaz liste dışındaki her şey yok sayılır', () {
      for (final raw in <Object?>[
        null,
        '',
        42,
        '/',
        '/kesfet',
        '/profil',
        '/business',
        'https://kotu.example/bag/$_id',
        '//kotu.example/bag/$_id',
        '/bag/$_id/extra',
        '/bag/$_id?x=1',
        '/bag/$_id#x',
        '/bag/$_id ',
        ' /bag/$_id',
        '/bag/../profil',
        '/bag/',
        '/order/',
        '/Bag/$_id',
        '/bags/$_id',
      ]) {
        expect(safeNotificationRoute(raw), isNull, reason: '$raw');
      }
    });

    test('uuid olmayan id geçmez', () {
      expect(safeNotificationRoute('/bag/123'), isNull);
      expect(safeNotificationRoute('/bag/bag-1'), isNull);
      expect(safeNotificationRoute('/order/order-7'), isNull);
      expect(safeNotificationRoute('/bag/${_id}0'), isNull);
      expect(safeNotificationRoute('/bag/${_id.replaceAll('-', '')}'), isNull);
    });
  });

  group('routeFromData', () {
    test('rota anahtarını okur', () {
      expect(routeFromData({'rota': '/order/$_id', 'tur': 'x'}), '/order/$_id');
    });

    test('data yok ya da rota yoksa null', () {
      expect(routeFromData(null), isNull);
      expect(routeFromData(const {}), isNull);
      expect(routeFromData({'rota': '/'}), isNull);
    });
  });
}
