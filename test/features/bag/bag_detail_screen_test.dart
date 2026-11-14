import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/router/app_router.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/main.dart';
import 'package:go_router/go_router.dart';

final _today = DateTime.now();
DateTime _at(int h, [int m = 0]) =>
    DateTime(_today.year, _today.month, _today.day, h, m);

Widget _app(DateTime now) {
  DateTime clock() => now;
  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(clock),
      mockBagRepositoryProvider.overrideWithValue(
        MockBagRepository(clock: clock),
      ),
    ],
    child: const GidaApp(),
  );
}

Future<void> _load(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

/// Keşfet'ten verilen işletmenin kartına dokunup detayı açar.
Future<void> _openDetail(WidgetTester tester, String businessName) async {
  await _load(tester);
  final card = find.text(businessName).first;
  await tester.ensureVisible(card);
  await tester.tap(card);
  await tester.pump();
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

  testWidgets('kart detayı alt bar olmadan açar, geri dönülür', (tester) async {
    await tester.pumpWidget(_app(_at(15)));
    await _openDetail(tester, 'Moda Fırını');

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('MF'), findsOneWidget);
    expect(find.text('4,7'), findsOneWidget);
    expect(find.text('(128 değerlendirme) · Fırın'), findsOneWidget);
    expect(find.text('Bugün 19:00–20:00'), findsOneWidget);
    expect(find.text('Moda Caddesi, Kadıköy'), findsOneWidget);
    expect(
      find.text(
        'Günün ekmek ve poğaçaları. Akşam elimizde ne kalırsa onu paketliyoruz.',
      ),
      findsOneWidget,
    );
    expect(find.text("Bugün 17:00'ye kadar ücretsiz iptal"), findsOneWidget);
    expect(find.text('Rezerve et ve öde'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('"Az önce eklendi" satırı da detayı açar', (tester) async {
    await tester.pumpWidget(_app(_at(15)));
    await _openDetail(tester, 'Caferağa Lokantası');

    expect(find.text('(86 değerlendirme) · Restoran'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('favori durumu Keşfet kartıyla paylaşılır', (tester) async {
    await tester.pumpWidget(_app(_at(15)));
    await _openDetail(tester, 'Moda Fırını');

    await tester.tap(find.byTooltip('Favorilere ekle'));
    await tester.pump();
    expect(find.byTooltip('Favorilerden çıkar'), findsOneWidget);

    await tester.tap(find.byTooltip('Geri'));
    await tester.pumpAndSettle();
    // Favori işletme bazlı: Moda Fırını'nın iki paketinin kalbi de dolu.
    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    // Repository'ye yazma (mock gecikmesi) bitsin.
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('paylaş butonu yok (favori ve geri var)', (tester) async {
    await tester.pumpWidget(_app(_at(15)));
    await _openDetail(tester, 'Moda Fırını');

    expect(find.byTooltip('Paylaş'), findsNothing);
    expect(find.byIcon(Icons.ios_share), findsNothing);
    expect(find.byTooltip('Geri'), findsOneWidget);
  });

  testWidgets('tükenmiş pakette buton pasif ve "Tükendi"', (tester) async {
    await tester.pumpWidget(_app(_at(15)));
    await _load(tester);

    // Doğrudan rota ile (paylaşılan bağlantı gibi) açılır.
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .push(AppRoutes.bag('bag-8'));
    await tester.pump();
    await _load(tester);

    expect(find.text('Moda Manav & Market'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Tükendi'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('teslim bitişine 30 dk kala rezervasyon kapanır', (tester) async {
    await tester.pumpWidget(_app(_at(19, 40)));
    await _openDetail(tester, 'Moda Fırını');

    expect(find.text('Rezervasyon kapandı'), findsOneWidget);
    expect(find.text('Ücretsiz iptal süresi doldu'), findsOneWidget);
  });
}
