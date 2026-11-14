import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/router/app_router.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/orders/presentation/widgets/pay_button.dart';
import 'package:gida_app/main.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

final _today = DateTime.now();
DateTime _at(int h, [int m = 0]) =>
    DateTime(_today.year, _today.month, _today.day, h, m);

String _price(double value) => Formatters.price(value);

Widget _app(DateTime now, MockBagRepository bags) => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(() => now),
    mockBagRepositoryProvider.overrideWithValue(bags),
  ],
  child: const GidaApp(),
);

/// Mock gecikmelerini (300ms) geçip ekranın oturmasını bekler.
Future<void> _load(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

/// Paket detayını rota ile açar ve "Rezerve et ve öde"ye basar.
Future<void> _openCheckout(WidgetTester tester, String bagId) async {
  await _load(tester);
  GoRouter.of(tester.element(find.byType(NavigationBar)))
      .push(AppRoutes.bag(bagId));
  await tester.pump();
  await _load(tester);
  await tester.tap(find.text('Rezerve et ve öde'));
  await tester.pumpAndSettle();
}

/// "X ₺ öde"ye basar; mock ödeme (1,5 sn) ve sipariş (300ms) sürer.
Future<void> _pay(WidgetTester tester) async {
  final button = find.byType(PayButton);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump(const Duration(milliseconds: 300));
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

  testWidgets('başarılı sipariş: özet → ödeme → onay → Keşfet kartı → iptal', (
    tester,
  ) async {
    final now = _at(15);
    final bags = MockBagRepository(clock: () => now);
    await tester.pumpWidget(_app(now, bags));
    await _openCheckout(tester, 'bag-1');

    // Ödeme özeti.
    expect(find.text('Siparişini onayla'), findsOneWidget);
    expect(find.text('Sürpriz paket · Bugün 19:00–20:00'), findsOneWidget);
    expect(find.text('Kart •••• 4242'), findsOneWidget);
    expect(find.text('Paket fiyatı (1 × ${_price(60)})'), findsOneWidget);
    expect(find.text('${_price(120)} tasarruf'), findsOneWidget);
    expect(
      find.text(
        "Bugün 17:00'ye kadar ücretsiz iptal edebilirsin. "
        'Sonrasında ve gelmezsen ücret iade edilmez.',
      ),
      findsOneWidget,
    );
    expect(find.text('${_price(60)} öde'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Adet: en az 1, en fazla min(2, kalan).
    final decrease = find.byTooltip('Azalt');
    final increase = find.byTooltip('Artır');
    IconButton button(Finder f) => tester.widget<IconButton>(
      find.ancestor(of: f, matching: find.byType(IconButton)),
    );
    expect(button(decrease).onPressed, isNull);
    await tester.tap(increase);
    await tester.pump();
    expect(find.text('Paket fiyatı (2 × ${_price(60)})'), findsOneWidget);
    expect(find.text('${_price(240)} tasarruf'), findsOneWidget);
    expect(button(increase).onPressed, isNull);

    // Kart satırı yalnızca bilgi: "Değiştir" yok.
    expect(find.text('Değiştir'), findsNothing);
    expect(find.text('Ödeme yöntemi'), findsOneWidget);

    // Ödeme sırasında yükleniyor göstergesi.
    await tester.tap(find.text('${_price(120)} öde'));
    await tester.pump();
    expect(find.bySemanticsLabel('Ödeme yapılıyor'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 300));
    await _load(tester);

    // Sipariş onayı.
    expect(find.text('Siparişini onayla'), findsNothing);
    expect(find.text('Paketin ayrıldı!'), findsOneWidget);
    expect(
      find.text('Moda Fırını seni bekliyor. Teslim alırken bu kodu göster.'),
      findsOneWidget,
    );
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d{3} \d{3}$')), findsOneWidget);
    expect(find.text('Teslim alma · 2 paket'), findsOneWidget);
    expect(find.text('Moda Caddesi, Kadıköy'), findsOneWidget);
    expect(
      find.text("Siparişi iptal et · 17:00'ye kadar ücretsiz"),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
    expect(bags.currentBag('bag-1')!.remainingCount, 1);

    // Kapat → Keşfet'te aktif sipariş kartı.
    await tester.tap(find.byTooltip('Kapat'));
    await _load(tester);
    await _load(tester);
    expect(find.text('Paketin seni bekliyor'), findsOneWidget);
    expect(find.text('Son 1 paket'), findsWidgets);

    // Kart siparişi açar.
    await tester.tap(find.text('Paketin seni bekliyor'));
    await tester.pump();
    await _load(tester);
    expect(find.text('Paketin ayrıldı!'), findsOneWidget);

    // İptal: önce vazgeç, sonra onayla.
    await tester.tap(find.text("Siparişi iptal et · 17:00'ye kadar ücretsiz"));
    await tester.pumpAndSettle();
    expect(find.text('Siparişi iptal et?'), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('Paketin ayrıldı!'), findsOneWidget);

    await tester.tap(find.text("Siparişi iptal et · 17:00'ye kadar ücretsiz"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İptal et'));
    await tester.pump();
    await _load(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Paketin seni bekliyor'), findsNothing);
    expect(
      find.text('Siparişin iptal edildi. Ücret kartına iade edilecek.'),
      findsOneWidget,
    );
    expect(bags.currentBag('bag-1')!.remainingCount, 3);
  });

  testWidgets('son paket o arada satılırsa panel açık kalır, hata gösterilir', (
    tester,
  ) async {
    final now = _at(15);
    final bags = MockBagRepository(clock: () => now);
    await tester.pumpWidget(_app(now, bags));
    await _openCheckout(tester, 'bag-2');

    // Tek paket kaldığı için + pasif.
    final increase = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Artır'),
        matching: find.byType(IconButton),
      ),
    );
    expect(increase.onPressed, isNull);

    // Başka bir kullanıcı son paketi alır.
    expect(bags.tryReserve('bag-2', 1), isTrue);
    await _pay(tester);

    expect(find.text('Siparişini onayla'), findsOneWidget);
    expect(find.text('Üzgünüz, son paket az önce satıldı.'), findsOneWidget);
    expect(find.text('Paketin ayrıldı!'), findsNothing);
    expect(find.text('${_price(80)} öde'), findsOneWidget);
  });

  testWidgets('aynı işletmeden 3. paket limit hatası verir', (tester) async {
    final now = _at(15);
    final bags = MockBagRepository(clock: () => now);
    await tester.pumpWidget(_app(now, bags));

    // Önce 2 paket al.
    await _openCheckout(tester, 'bag-3');
    await tester.tap(find.byTooltip('Artır'));
    await tester.pump();
    await _pay(tester);
    expect(find.text('Paketin ayrıldı!'), findsOneWidget);

    await tester.tap(find.byTooltip('Kapat'));
    await _load(tester);
    await _openCheckout(tester, 'bag-3');
    await _pay(tester);

    expect(
      find.text('Bu işletmeden bugün 2 paket aldın; günlük sınıra ulaştın.'),
      findsOneWidget,
    );
  });

  testWidgets('iptal süresi geçtiyse iptal butonu yerine not gösterilir', (
    tester,
  ) async {
    final now = _at(17, 30);
    final bags = MockBagRepository(clock: () => now);
    await tester.pumpWidget(_app(now, bags));
    await _openCheckout(tester, 'bag-1');

    expect(
      find.text(
        'Bu sipariş için ücretsiz iptal süresi doldu. '
        'Gelmezsen ücret iade edilmez.',
      ),
      findsOneWidget,
    );
    await _pay(tester);

    expect(find.text('Paketin ayrıldı!'), findsOneWidget);
    expect(find.text('Ücretsiz iptal süresi doldu'), findsOneWidget);
    expect(find.textContaining('Siparişi iptal et'), findsNothing);
  });

  testWidgets('"Siparişlerime git" Siparişlerim sekmesini açar', (
    tester,
  ) async {
    final now = _at(15);
    final bags = MockBagRepository(clock: () => now);
    await tester.pumpWidget(_app(now, bags));
    await _openCheckout(tester, 'bag-1');
    await _pay(tester);

    await tester.tap(find.text('Siparişlerime git'));
    await tester.pumpAndSettle();

    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 2);
  });
}
