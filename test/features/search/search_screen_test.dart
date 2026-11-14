import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/map/app_tile_layer.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/search/presentation/widgets/map_bag_card.dart';
import 'package:gida_app/features/search/presentation/widgets/price_marker.dart';
import 'package:gida_app/features/search/presentation/widgets/search_result_tile.dart';
import 'package:gida_app/main.dart';
import 'package:gida_app/features/search/presentation/widgets/view_mode_toggle.dart';

/// Konum izni verilmemiş gibi davranır (varsayılan Moda kullanılır).
class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

final _today = DateTime.now();
DateTime _at(int h, [int m = 0]) =>
    DateTime(_today.year, _today.month, _today.day, h, m);

Widget _app({DateTime? now}) {
  DateTime clock() => now ?? _at(15);
  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(clock),
      mockBagRepositoryProvider.overrideWithValue(
        MockBagRepository(clock: clock),
      ),
      locationServiceProvider.overrideWithValue(_NoLocation()),
      mapTilesEnabledProvider.overrideWithValue(false),
    ],
    child: const GidaApp(),
  );
}

Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

Future<void> _openSearch(WidgetTester tester, {DateTime? now}) async {
  await tester.pumpWidget(_app(now: now));
  await _load(tester);
  await tester.tap(find.text('Ara'));
  await _load(tester);
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

Finder _resultNamed(String name) => find.descendant(
  of: find.byType(SearchResultTile),
  matching: find.text(name),
);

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

  testWidgets('başlangıç: klavye açılmaz, "Ne arıyorsun?" ve kategoriler', (
    tester,
  ) async {
    await _openSearch(tester);

    expect(find.text('Ne arıyorsun?'), findsOneWidget);
    for (final name in ['Fırın', 'Pastane', 'Restoran', 'Market', 'Kafe']) {
      expect(find.text(name), findsOneWidget);
    }
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode?.hasFocus ?? false, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.takeException(), isNull);

    // Kategori kutusu filtreyi seçer.
    await tester.tap(find.text('Pastane'));
    await _load(tester);
    expect(find.text('1 paket bulundu'), findsOneWidget);
    expect(_resultNamed('Bahariye Pastanesi'), findsOneWidget);
    expect(find.bySemanticsLabel('Filtreler, 1 aktif'), findsOneWidget);
  });

  testWidgets(
    'Keşfet "Tümünü gör": seçili kategoriyle Ara liste modunda açılır',
    (tester) async {
      await tester.pumpWidget(_app());
      await _load(tester);
      await tester.tap(find.text('Pastane').first);
      await _load(tester);
      await tester.tap(find.text('Tümünü gör'));
      await _load(tester);

      expect(find.byType(SearchResultTile), findsOneWidget);
      expect(_resultNamed('Bahariye Pastanesi'), findsOneWidget);
      expect(find.bySemanticsLabel('Filtreler, 1 aktif'), findsOneWidget);
      expect(find.byType(MapBagCard), findsNothing);
    },
  );

  testWidgets('Keşfet "Tümünü gör": kategori yoksa tüm paketler listelenir', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await _load(tester);
    await tester.tap(find.text('Tümünü gör'));
    await _load(tester);

    // Kategori ızgarası değil, sonuç listesi açılır; filtre rozeti yok.
    expect(find.text('Ne arıyorsun?'), findsNothing);
    expect(find.byType(SearchResultTile), findsWidgets);
  });

  testWidgets('arama: 300ms bekler, sonuçları ve "Son 1 paket"i gösterir', (
    tester,
  ) async {
    await _openSearch(tester);

    await tester.enterText(find.byType(TextField), 'pastA');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Ne arıyorsun?'), findsOneWidget); // henüz uygulanmadı
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('1 paket bulundu'), findsOneWidget);
    expect(find.textContaining('Son 1 paket'), findsOneWidget);

    await _type(tester, 'POĞAÇA');
    expect(find.text('2 paket bulundu'), findsOneWidget);
    expect(_resultNamed('Moda Fırını'), findsOneWidget);
    expect(_resultNamed('Kadife Sokak Kahvecisi'), findsOneWidget);

    // Açıklamada aranan kelime kalın.
    final description = tester.widget<RichText>(
      find.descendant(
        of: find.byType(SearchResultTile).first,
        matching: find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().contains('poğaça') &&
              w.text.toPlainText().contains('Günün'),
        ),
      ),
    );
    final bold = <String>[];
    description.text.visitChildren((span) {
      if (span is TextSpan && span.style?.fontWeight == FontWeight.w800) {
        bold.add(span.text ?? '');
      }
      return true;
    });
    expect(bold, ['poğaça']);

    // Temizle (×) aramayı sıfırlar.
    await tester.tap(find.byTooltip('Temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Ne arıyorsun?'), findsOneWidget);
    expect(find.byTooltip('Temizle'), findsNothing);

    // Sonuca dokununca detay açılır.
    await _type(tester, 'bahariye');
    await tester.tap(_resultNamed('Bahariye Pastanesi'));
    await _load(tester);
    expect(find.text('Rezerve et ve öde'), findsOneWidget);
  });

  testWidgets('sonuç yok: mesaj ve "Filtreleri temizle"', (tester) async {
    await _openSearch(tester);

    await tester.tap(find.text('Şimdi alınabilir')); // 15:00'te hiçbiri
    await _type(tester, 'börek');
    expect(find.text('Aramana uygun paket bulamadık'), findsOneWidget);
    expect(find.text('0 paket bulundu'), findsOneWidget);

    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Ne arıyorsun?'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.bySemanticsLabel('Filtreler'), findsOneWidget);
  });

  testWidgets('hızlı çipler tek başına ve birlikte', (tester) async {
    await _openSearch(tester, now: _at(18, 40));

    await tester.tap(find.text('Şimdi alınabilir'));
    await tester.pumpAndSettle();
    expect(find.text('1 paket bulundu'), findsOneWidget);
    expect(_resultNamed('Kadife Sokak Kahvecisi'), findsOneWidget);

    await tester.tap(find.text('Şimdi alınabilir'));
    await tester.ensureVisible(find.text('${Formatters.price(100)} altı'));
    await tester.tap(find.text('${Formatters.price(100)} altı'));
    await tester.pumpAndSettle();
    // 18:40'ta Börekçi kapandı; 100 ₺ dahil: 45, 55, 60, 80, 90, 100 ₺.
    expect(find.text('6 paket bulundu'), findsOneWidget);

    await tester.ensureVisible(find.text('Vegan'));
    await tester.tap(find.text('Vegan'));
    await tester.pumpAndSettle();
    expect(find.text('1 paket bulundu'), findsOneWidget);
    expect(find.bySemanticsLabel('Filtreler, 2 aktif'), findsOneWidget);
  });

  testWidgets('filtre paneli: canlı sayı, Temizle, uygula', (tester) async {
    await _openSearch(tester);

    await tester.tap(find.bySemanticsLabel('Filtreler'));
    await tester.pumpAndSettle();
    expect(find.text('8 paketi göster'), findsOneWidget);

    final sheet = find.byType(BottomSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));

    await tester.tap(inSheet('Fırın'));
    await tester.pump();
    expect(find.text('3 paketi göster'), findsOneWidget);

    await tester.ensureVisible(inSheet('Vejetaryen'));
    await tester.tap(inSheet('Vejetaryen'));
    await tester.pump();
    expect(find.text('3 paketi göster'), findsOneWidget);

    await tester.ensureVisible(inSheet('Fiyat'));
    await tester.tap(inSheet('Fiyat'));
    await tester.pump();

    // Temizle taslağı sıfırlar, panel açık kalır.
    await tester.tap(find.text('Temizle'));
    await tester.pump();
    expect(find.text('8 paketi göster'), findsOneWidget);

    await tester.ensureVisible(inSheet('Kafe'));
    await tester.tap(inSheet('Kafe'));
    await tester.pump();
    await tester.tap(find.text('1 paketi göster'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('1 paket bulundu'), findsOneWidget);
    expect(_resultNamed('Kadife Sokak Kahvecisi'), findsOneWidget);
  });

  testWidgets('harita: işaretçi seçimi, özet kart, atıf', (tester) async {
    await _openSearch(tester);
    await _type(tester, 'moda');
    expect(find.text('2 paket bulundu'), findsOneWidget);

    await tester.tap(find.text('Harita'));
    await tester.pumpAndSettle();

    expect(find.byType(PriceMarker), findsNWidgets(2));
    // Aynı işletmenin iki paketi aynı noktada; işaretçiler üst üste binmez.
    final rects = [
      for (final e in find.byType(PriceMarker).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ];
    expect(rects[0].overlaps(rects[1]), isFalse);
    expect(find.bySemanticsLabel('Konumun'), findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    expect(find.byTooltip('Konumuma git'), findsOneWidget);
    expect(find.byType(MapBagCard), findsNothing);

    await tester.tap(find.byType(PriceMarker).first);
    await tester.pumpAndSettle();
    expect(find.byType(MapBagCard), findsOneWidget);
    final selected = tester
        .widgetList<PriceMarker>(find.byType(PriceMarker))
        .where((m) => m.selected);
    expect(selected, hasLength(1));

    await tester.tap(find.byTooltip('Konumuma git'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(MapBagCard));
    await _load(tester);
    expect(find.text('Rezerve et ve öde'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
