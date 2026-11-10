import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:gida_app/main.dart';

final _today = DateTime.now();
DateTime _at(int h, [int m = 0]) =>
    DateTime(_today.year, _today.month, _today.day, h, m);

/// Testin saati ilerletebilmesi için değiştirilebilir.
late DateTime _now;
late MockBagRepository _bags;
late MockOrderRepository _orders;

void _setUpData({bool seedHistory = true}) {
  _now = _at(16, 45);
  _bags = MockBagRepository(clock: () => _now);
  _orders = MockOrderRepository(
    bags: _bags,
    seedHistory: seedHistory,
    clock: () => _now,
  );
}

Widget _app() => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(() => _now),
    mockBagRepositoryProvider.overrideWithValue(_bags),
    orderRepositoryProvider.overrideWithValue(_orders),
  ],
  child: const GidaApp(),
);

Future<void> _load(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

Future<void> _openOrdersTab(WidgetTester tester) async {
  await _load(tester);
  await tester.tap(find.text('Siparişlerim'));
  await _load(tester);
}

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first.reset();
  });

  testWidgets('aktif sipariş yoksa boş durum, buton Keşfet\'e götürür', (
    tester,
  ) async {
    _setUpData();
    await tester.pumpWidget(_app());
    await _openOrdersTab(tester);

    expect(find.text('Aktif (0)'), findsOneWidget);
    expect(find.text('Henüz aktif siparişin yok'), findsOneWidget);
    expect(
      find.text('Yakınındaki paketlere göz at, akşamı birlikte kurtaralım.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Paketleri keşfet'));
    await _load(tester);
    expect(find.text('Bugün neyi kurtarıyoruz?'), findsOneWidget);
  });

  testWidgets('geçmiş yoksa "Henüz geçmiş siparişin yok"', (tester) async {
    _setUpData(seedHistory: false);
    await tester.pumpWidget(_app());
    await _openOrdersTab(tester);

    await tester.tap(find.text('Geçmiş'));
    await _load(tester);
    expect(find.text('Henüz geçmiş siparişin yok'), findsOneWidget);
    expect(find.textContaining('kurtardın'), findsNothing);
  });

  testWidgets('aktif kart: geri sayım, kod, QR sayfası, debug teslim', (
    tester,
  ) async {
    _setUpData();
    final order = (await tester.runAsync(
      () => _orders.createOrder('bag-1', 2),
    ))!;
    await tester.pumpWidget(_app());
    await _openOrdersTab(tester);

    expect(find.text('Aktif (1)'), findsOneWidget);
    expect(find.text('Bugün 19:00–20:00'), findsOneWidget);
    expect(find.text('2 sa 15 dk sonra'), findsOneWidget);
    expect(find.text('Moda Fırını'), findsOneWidget);
    expect(
      find.text('2 paket · ${Formatters.price(120)} · Moda Caddesi'),
      findsOneWidget,
    );
    expect(find.text(Formatters.pickupCode(order.pickupCode)), findsOneWidget);
    expect(
      find.text('Teslim saati gelince işletmeye git ve QR kodunu göster.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Geri sayım dakikada bir güncellenir.
    _now = _at(16, 46);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('2 sa 14 dk sonra'), findsOneWidget);

    // QR'ı göster → sipariş sayfası; kapatınca Siparişlerim'e dönülür.
    await tester.tap(find.text("QR'ı göster"));
    await _load(tester);
    expect(find.text('Paketin ayrıldı!'), findsOneWidget);
    await tester.tap(find.byTooltip('Kapat'));
    await _load(tester);
    expect(find.text('Aktif (1)'), findsOneWidget);

    // Karta dokunmak da açar.
    await tester.tap(find.text('Moda Fırını'));
    await _load(tester);
    expect(find.text('Paketin ayrıldı!'), findsOneWidget);
    await tester.tap(find.byTooltip('Kapat'));
    await _load(tester);

    // Debug: uzun basınca teslim alındı.
    await tester.longPress(find.text('Moda Fırını'));
    await _load(tester);
    expect(find.text('Aktif (0)'), findsOneWidget);
    expect(find.text('Henüz aktif siparişin yok'), findsOneWidget);

    await tester.tap(find.text('Geçmiş'));
    await _load(tester);
    expect(find.text('Bugüne kadar 6 paket kurtardın'), findsOneWidget);
    expect(find.text('Paketi nasıl buldun?'), findsNWidgets(2));
  });

  testWidgets('geçmiş: özet, durumlar ve puanlama', (tester) async {
    _setUpData();
    await tester.pumpWidget(_app());
    await _openOrdersTab(tester);
    await tester.tap(find.text('Geçmiş'));
    await _load(tester);

    expect(find.text('Bugüne kadar 4 paket kurtardın'), findsOneWidget);
    expect(
      find.text('Toplam ${Formatters.price(580)} tasarruf ettin'),
      findsOneWidget,
    );
    expect(find.text('Teslim alındı'), findsNWidgets(3));
    expect(find.text('İptal edildi'), findsOneWidget);
    expect(
      find.textContaining('${Formatters.price(70)} iade edildi'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Yalnızca puansız teslim alınmış siparişte yıldızlar var.
    expect(find.text('Paketi nasıl buldun?'), findsOneWidget);
    for (var i = 1; i <= 5; i++) {
      final star = tester.getSize(find.byTooltip('$i yıldız'));
      expect(star.height, greaterThanOrEqualTo(44));
    }

    await tester.tap(find.byTooltip('4 yıldız'));
    await tester.pump();
    expect(find.text('Paketi nasıl buldun?'), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Teşekkürler!'), findsOneWidget);
    await _load(tester);

    expect(
      (await tester.runAsync(() => _orders.getOrderById('order-past-1')))!
          .rating,
      4,
    );
    // Satırda dolu küçük yıldız + puan (5, 4 ve yeni 4).
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
    expect(find.text('Paketi nasıl buldun?'), findsNothing);

    // En alttaki "gelmedi" satırı.
    await tester.scrollUntilVisible(
      find.text('Teslim alınmadı'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Kadıköy Simitçisi'), findsOneWidget);
  });
}
