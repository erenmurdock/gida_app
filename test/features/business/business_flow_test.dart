import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/map/app_tile_layer.dart';
import 'package:gida_app/core/router/app_router.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/business/data/mock_business_repository.dart';
import 'package:gida_app/features/business/domain/business_stats.dart';
import 'package:gida_app/features/business/presentation/providers/app_mode_providers.dart';
import 'package:gida_app/features/business/presentation/providers/business_providers.dart';
import 'package:gida_app/features/business/presentation/widgets/panel/today_bag_card.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:gida_app/features/orders/presentation/widgets/quantity_selector.dart';
import 'package:gida_app/main.dart';

/// Konum izni verilmemiş gibi davranır (varsayılan Moda kullanılır).
class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

final _today = DateTime.now();
DateTime _now() => DateTime(_today.year, _today.month, _today.day, 15);

late MockBusinessRepository _businesses;
late MockBagRepository _bags;
late MockOrderRepository _orders;

void _setUpData({bool ownsModaFirini = true}) {
  _businesses = MockBusinessRepository(
    clock: _now,
    seedMemberships: ownsModaFirini,
  );
  _bags = MockBagRepository(
    clock: _now,
    businessLookup: _businesses.currentBusiness,
  );
  _orders = MockOrderRepository(bags: _bags, clock: _now);
}

Widget _app() => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(_now),
    mockBusinessRepositoryProvider.overrideWithValue(_businesses),
    mockBagRepositoryProvider.overrideWithValue(_bags),
    orderRepositoryProvider.overrideWithValue(_orders),
    locationServiceProvider.overrideWithValue(_NoLocation()),
    mapTilesEnabledProvider.overrideWithValue(false),
  ],
  child: const GidaApp(),
);

/// Mock gecikmeleri (300ms) ve sayfa geçişleri. Sonsuz animasyon olmadığı
/// için `pumpAndSettle` biter; önce süre ilerletilir.
Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) => tester
    .scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);

Future<void> _tapText(WidgetTester tester, String text) async {
  await _scrollTo(tester, find.text(text));
  await tester.tap(find.text(text));
  await _load(tester);
}

Future<void> _openProfile(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await _load(tester);
  await tester.tap(find.text('Profil'));
  await _load(tester);
}

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await _scrollTo(tester, field);
  await tester.enterText(field, text);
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

  testWidgets('başvuru → onay → işletme modu → paket aç → Keşfet\'te görünür', (
    tester,
  ) async {
    _setUpData(ownsModaFirini: false);
    await _openProfile(tester);

    await _tapText(tester, 'İşletme sahibi misin?');
    expect(find.text('İşletme başvurusu'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Adım 1 / 3')), findsOneWidget);

    // 1. adım: boş geçilemez.
    await _tapText(tester, 'Devam');
    expect(find.text('İşletme adı boş olamaz.'), findsOneWidget);
    expect(find.text('Kategori seç.'), findsOneWidget);

    await _enter(tester, 'İşletme adı', 'Göztepe Ekmek Evi');
    await _scrollTo(tester, find.text('Pastane'));
    await tester.tap(find.text('Fırın'));
    await _enter(tester, 'Açık adres', 'Göztepe Mah. Tütüncü Sok. 3');
    await _tapText(tester, 'Devam');

    // 2. adım: vergi no ve IBAN doğrulaması.
    expect(find.bySemanticsLabel(RegExp(r'^Adım 2 / 3')), findsOneWidget);
    expect(find.textContaining('Ödemeler bu hesaba aktarılır'), findsOneWidget);
    await _enter(tester, 'Vergi kimlik numarası', '12345');
    await _enter(tester, 'IBAN', 'TR12 3456');
    await _tapText(tester, 'Devam');
    expect(
      find.text('Vergi kimlik numarası 10 veya 11 haneli olmalı.'),
      findsOneWidget,
    );
    expect(
      find.text('IBAN TR ile başlamalı ve 26 karakter olmalı.'),
      findsOneWidget,
    );
    // Biçim doğru ama son rakam yanlış: mod-97 sağlaması yakalar.
    await _enter(tester, 'Vergi kimlik numarası', '1234567890');
    await _enter(tester, 'IBAN', 'TR33 0006 1005 1978 6457 8413 27');
    await _tapText(tester, 'Devam');
    expect(
      find.text('IBAN numarasını kontrol et, bir rakam yanlış olabilir.'),
      findsOneWidget,
    );
    await _enter(tester, 'IBAN', 'tr33 0006 1005 1978 6457 8413 26');
    await _tapText(tester, 'Devam');

    // 3. adım: özet; onay kutusu işaretlenmeden gönderilemez.
    expect(find.text('Göztepe Ekmek Evi'), findsOneWidget);
    expect(find.text('TR33 0006 1005 1978 6457 8413 26'), findsOneWidget);
    expect(find.textContaining('İlk ay komisyonsuz'), findsOneWidget);
    FilledButton submit() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Başvuruyu gönder'),
    );
    expect(submit().onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(submit().onPressed, isNotNull);
    await tester.tap(find.text('Başvuruyu gönder'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Başvurun alındı'), findsOneWidget);

    // Kaydedilen IBAN boşluksuz.
    final applied = _businesses.currentBusiness('biz-new-1')!;
    expect(applied.iban, 'TR330006100519786457841326');

    await tester.tap(find.text("Profil'e dön"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Başvurun inceleniyor'), findsOneWidget);

    // Mock 1 sn sonra onaylar; kart kendiliğinden değişir.
    await tester.pump(const Duration(seconds: 1));
    await _load(tester);
    expect(find.text('İşletme moduna geç'), findsOneWidget);
    expect(find.text('Göztepe Ekmek Evi'), findsOneWidget);

    // İşletme modu: müşteri alt barı yok, bugün paket yok.
    await _tapText(tester, 'İşletme moduna geç');
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('İşletme modu'), findsOneWidget);
    expect(find.text('Göztepe Ekmek Evi'), findsOneWidget);
    expect(find.text('Bugün henüz paket açmadın'), findsOneWidget);
    // Onay + 1 ay: kalan gün o ayın gün sayısı kadar.
    final freeDays = _businesses
        .currentBusiness('biz-new-1')!
        .freeDaysLeft(_now());
    expect(freeDays, inInclusiveRange(28, 31));
    await _scrollTo(tester, find.textContaining('$freeDays gün kaldı'));
    expect(find.textContaining('$freeDays gün kaldı'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await tester.pumpAndSettle();

    await _tapText(tester, 'Paket aç');
    expect(find.text('Bugünkü paketi aç'), findsOneWidget);
    expect(
      find.text("Rezervasyon 19:30'da kapanır, ücretsiz iptal 17:00'ye kadar."),
      findsOneWidget,
    );
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Günün ekmek ve poğaçaları.');
    await tester.enterText(fields.at(1), '150');
    await tester.enterText(fields.at(2), '50');
    await tester.pump();
    expect(find.text('Müşteri %67 indirim görecek'), findsOneWidget);
    await tester.tap(find.text('3 paketi yayınla'));
    await tester.pump(const Duration(milliseconds: 300));
    await _load(tester);

    expect(find.text('Paketin yayında.'), findsOneWidget);
    expect(find.byType(TodayBagCard), findsOneWidget);
    expect(find.text('Yayında'), findsOneWidget);

    // Müşteri moduna dönünce Keşfet'te görünür.
    await _tapText(tester, 'Müşteri moduna geç');
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Keşfet'));
    await _load(tester);
    await _scrollTo(tester, find.text('Göztepe Ekmek Evi').first);
    expect(find.text('Göztepe Ekmek Evi'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('panel: Moda Fırını paketi, bekleyenler, kazanç, adet ekle', (
    tester,
  ) async {
    _setUpData();
    await _openProfile(tester);
    expect(find.text('Moda Fırını'), findsOneWidget);
    await _tapText(tester, 'İşletme moduna geç');

    expect(find.text('Moda Fırını'), findsOneWidget);
    expect(find.text('Bugünkü paket · 19:00–20:00'), findsOneWidget);
    expect(
      find.text('Sürpriz ekmek paketi · ${Formatters.price(60)}'),
      findsOneWidget,
    );
    expect(find.text('Yayında'), findsOneWidget);
    expect(find.bySemanticsLabel('5 açıldı'), findsOneWidget);
    expect(find.bySemanticsLabel('2 satıldı'), findsOneWidget);
    expect(find.bySemanticsLabel('3 kaldı'), findsOneWidget);

    await _scrollTo(tester, find.text('Mert A.'));
    expect(find.text('1 kişi · 1 paket'), findsOneWidget);
    expect(find.text('1 paket · kod sonu 207'), findsOneWidget);
    expect(find.text('Bekliyor'), findsOneWidget);
    expect(find.text('Selin Y.'), findsOneWidget);
    expect(find.text('Teslim edildi'), findsOneWidget);

    final expected = computeEarnings(
      _orders.ordersOfBusiness('biz-1'),
      _now(),
    ).net;
    final freeDays = _businesses.currentBusiness('biz-1')!.freeDaysLeft(_now());
    // Üyelik (rol) okunduktan sonra kazanç okunur: iki ardışık mock gecikmesi.
    await _load(tester);
    await _scrollTo(tester, find.text('Bu ay kazancın'));
    expect(find.text(Formatters.price(expected)), findsOneWidget);
    expect(find.textContaining('$freeDays gün kaldı'), findsOneWidget);

    // "Teslim et · QR okut" → /business/scan: pickup_scan_test.dart
    // (sahte kamerayla).

    // + Paket ekle: 2 paket → 7 açıldı, 5 kaldı; Keşfet de görür.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Paket ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Artır'));
    await tester.pump();
    await tester.tap(find.text('2 paket ekle'));
    await _load(tester);
    expect(find.bySemanticsLabel('7 açıldı'), findsOneWidget);
    expect(find.bySemanticsLabel('5 kaldı'), findsOneWidget);
    expect(_bags.currentBag('bag-1')!.remainingCount, 5);
  });

  testWidgets('düzenle: adet satılandan aşağı düşmez; fiyat/saat kilitli', (
    tester,
  ) async {
    _setUpData();
    await _openProfile(tester);
    await _tapText(tester, 'İşletme moduna geç');
    await _tapText(tester, 'Düzenle');

    expect(find.text('Paketi düzenle'), findsOneWidget);
    expect(find.text('Dünkü paketi kopyala'), findsNothing);
    expect(
      find.text('2 paket satıldı; adet bundan az olamaz.'),
      findsOneWidget,
    );
    // 5 → 2'ye kadar inilir, sonra azalt pasif.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('Azalt'), warnIfMissed: false);
      await tester.pump();
    }
    final selector = tester.widget<QuantitySelector>(
      find.byType(QuantitySelector),
    );
    expect(selector.value, 2);

    // Satış başladı: fiyat ve saatler kilitli (sunucu GB011 ile aynı).
    expect(
      find.text(
        'Satış başladığı için fiyat ve teslim saatleri değiştirilemez.',
      ),
      findsOneWidget,
    );
    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.at(1)).enabled, isFalse);
    expect(tester.widget<TextField>(fields.at(2)).enabled, isFalse);

    await tester.tap(find.text('Değişiklikleri kaydet'));
    await tester.pump(const Duration(milliseconds: 300));
    await _load(tester);
    expect(find.text('Değişiklikler kaydedildi.'), findsOneWidget);
    final saved = _bags.currentBag('bag-1')!;
    expect((saved.price, saved.totalCount, saved.remainingCount), (60, 2, 0));
    expect(find.text('Tükendi'), findsOneWidget);
  });

  testWidgets('paket aç: dünkü paketi kopyala', (tester) async {
    _setUpData();
    await tester.pumpWidget(_app());
    await _load(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GidaApp)),
    );

    // Kadıköy Simitçisi: bugün ve dün paketi yok.
    container.read(appModeProvider.notifier).switchToBusiness('biz-9');
    await _load(tester);
    expect(find.text('Kadıköy Simitçisi'), findsOneWidget);
    await _tapText(tester, 'Paket aç');
    await tester.tap(find.text('Dünkü paketi kopyala'));
    await _load(tester);
    expect(find.text('Dün açılmış bir paket yok.'), findsOneWidget);

    // Moda Fırını: dünkü paket bugünün saatleriyle forma gelir.
    container.read(appModeProvider.notifier).switchToBusiness('biz-1');
    await _load(tester);
    container.read(appRouterProvider).push(AppRoutes.businessBagNew);
    await _load(tester);
    await tester.tap(find.text('Dünkü paketi kopyala'));
    await _load(tester);
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.map((f) => f.controller!.text), [
      contains('ekmek'),
      '180',
      '60',
    ]);
    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    expect(find.text('Müşteri %67 indirim görecek'), findsOneWidget);
    expect(
      find.text('Seni favorileyen 23 kişiye bildirim gidecek'),
      findsOneWidget,
    );
  });
}
