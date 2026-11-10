import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/discover/data/mock_bag_repository.dart';
import 'package:gida_app/features/discover/presentation/providers/discover_providers.dart';
import 'package:gida_app/main.dart';

/// Mock gecikmesini (300ms) geçip ekranın oturmasını bekler.
Future<void> _load(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

Widget _app({bool hasActiveOrder = true}) => ProviderScope(
  overrides: [
    bagRepositoryProvider.overrideWithValue(
      MockBagRepository(hasActiveOrder: hasActiveOrder),
    ),
  ],
  child: const GidaApp(),
);

void main() {
  testWidgets('Alt navigasyon sekmeler arasında geçiş yapar', (tester) async {
    await tester.pumpWidget(_app());
    await _load(tester);

    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsNWidgets(3));
  });

  testWidgets('Keşfet: yükleniyor, sonra paketler ve aktif sipariş', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump();
    expect(find.text('Moda Fırını'), findsNothing);

    await _load(tester);
    expect(find.text('Bugün neyi kurtarıyoruz?'), findsOneWidget);
    expect(find.text('Paketin seni bekliyor'), findsOneWidget);
    expect(find.text('Moda Fırını'), findsWidgets);
    expect(find.text('60 ₺'), findsWidgets);
    expect(find.text('3 paket kaldı'), findsOneWidget);
  });

  testWidgets('Keşfet: telefon genişliğinde taşma olmaz', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await _load(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Keşfet: aktif sipariş yoksa kart gösterilmez', (tester) async {
    await tester.pumpWidget(_app(hasActiveOrder: false));
    await _load(tester);
    expect(find.text('Paketin seni bekliyor'), findsNothing);
  });

  testWidgets('Keşfet: kategori çipi listeyi süzer', (tester) async {
    await tester.pumpWidget(_app());
    await _load(tester);

    await tester.tap(find.text('Pastane'));
    await tester.pumpAndSettle();

    expect(find.text('Bahariye Pastanesi'), findsWidgets);
    expect(find.text('Moda Fırını'), findsNothing);
  });

  testWidgets('Keşfet: arama kutusu Ara sekmesine geçer', (tester) async {
    await tester.pumpWidget(_app());
    await _load(tester);

    await tester.tap(find.text('Fırın, pastane veya restoran ara'));
    await tester.pumpAndSettle();

    expect(find.text('Ara'), findsNWidgets(3));
  });
}
