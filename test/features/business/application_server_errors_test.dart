import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/map/app_tile_layer.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/business/data/mock_business_repository.dart';
import 'package:gida_app/features/business/domain/application_exception.dart';
import 'package:gida_app/features/business/domain/business.dart';
import 'package:gida_app/features/business/domain/business_application.dart';
import 'package:gida_app/features/business/presentation/providers/business_providers.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:gida_app/main.dart';

class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

/// Sunucu reddini taklit eder: sıradaki hatalar sırayla fırlatılır, bitince
/// mock başvuruyu kabul eder.
class _RejectingBusinesses extends MockBusinessRepository {
  _RejectingBusinesses(this.failures, {super.clock})
    : super(seedMemberships: false);

  final List<ApplicationException> failures;
  int attempts = 0;

  @override
  Future<Business> apply(String userId, BusinessApplication application) {
    attempts++;
    if (failures.isNotEmpty) throw failures.removeAt(0);
    return super.apply(userId, application);
  }
}

final _today = DateTime.now();
DateTime _now() => DateTime(_today.year, _today.month, _today.day, 15);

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

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await _scrollTo(tester, field);
  await tester.enterText(field, text);
}

/// Formu doldurup 3. adımda "Başvuruyu gönder"e basar.
Future<void> _fillAndSubmit(WidgetTester tester) async {
  await _enter(tester, 'İşletme adı', 'Göztepe Ekmek Evi');
  await _scrollTo(tester, find.text('Pastane'));
  await tester.tap(find.text('Fırın'));
  await _enter(tester, 'Açık adres', 'Göztepe Mah. Tütüncü Sok. 3');
  await _tapText(tester, 'Devam');
  await _enter(tester, 'Vergi kimlik numarası', '1234567890');
  await _enter(tester, 'IBAN', 'TR33 0006 1005 1978 6457 8413 26');
  await _tapText(tester, 'Devam');
  await tester.tap(find.byType(Checkbox));
  await tester.pump();
  await tester.tap(find.text('Başvuruyu gönder'));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Future<_RejectingBusinesses> _open(
  WidgetTester tester,
  List<ApplicationException> failures,
) async {
  final businesses = _RejectingBusinesses(failures, clock: _now);
  final bags = MockBagRepository(
    clock: _now,
    businessLookup: businesses.currentBusiness,
  );
  final orders = MockOrderRepository(bags: bags, clock: _now);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(_now),
        mockBusinessRepositoryProvider.overrideWithValue(businesses),
        mockBagRepositoryProvider.overrideWithValue(bags),
        orderRepositoryProvider.overrideWithValue(orders),
        locationServiceProvider.overrideWithValue(_NoLocation()),
        mapTilesEnabledProvider.overrideWithValue(false),
      ],
      child: const GidaApp(),
    ),
  );
  await _load(tester);
  await tester.tap(find.text('Profil'));
  await _load(tester);
  await _tapText(tester, 'İşletme sahibi misin?');
  return businesses;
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

  testWidgets('GB005: ilgili adıma döner, alan hatası düzenleyince kalkar', (
    tester,
  ) async {
    final businesses = await _open(tester, [
      const ApplicationFieldException(ApplicationField.iban),
    ]);
    await _fillAndSubmit(tester);

    // 2. adımdayız (Yetkili ve ödeme), IBAN alanının altında mesaj var.
    expect(find.bySemanticsLabel(RegExp(r'^Adım 2 / 3')), findsOneWidget);
    expect(find.text(ApplicationField.iban.message), findsOneWidget);
    expect(find.text('Başvurun alındı'), findsNothing);

    // IBAN düzeltilince hata kalkar; yeniden gönderilir.
    await _enter(tester, 'IBAN', 'TR330006100519786457841326');
    await tester.pump();
    expect(find.text(ApplicationField.iban.message), findsNothing);
    await _tapText(tester, 'Devam');
    // Onay kutusu işaretli kalmıştır.
    await tester.tap(find.text('Başvuruyu gönder'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Başvurun alındı'), findsOneWidget);
    expect(businesses.attempts, 2);
    // Mock'un otomatik onay zamanlayıcısı bitsin.
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('GB005: 1. adım alanı (ad) 1. adıma döndürür', (tester) async {
    await _open(tester, [
      const ApplicationFieldException(ApplicationField.name),
    ]);
    await _fillAndSubmit(tester);
    expect(find.bySemanticsLabel(RegExp(r'^Adım 1 / 3')), findsOneWidget);
    expect(find.text(ApplicationField.name.message), findsOneWidget);
  });

  testWidgets('GB006: sınır mesajı formun altında, adım değişmez', (
    tester,
  ) async {
    await _open(tester, [const ApplicationPendingException()]);
    await _fillAndSubmit(tester);
    expect(find.bySemanticsLabel(RegExp(r'^Adım 3 / 3')), findsOneWidget);
    expect(
      find.text(const ApplicationPendingException().message),
      findsOneWidget,
    );
  });
}
