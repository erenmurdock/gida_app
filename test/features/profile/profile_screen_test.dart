import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/location/location_providers.dart';
import 'package:gida_app/core/location/location_service.dart';
import 'package:gida_app/core/utils/clock.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/data/mock_bag_repository.dart';
import 'package:gida_app/features/bag/presentation/providers/bag_providers.dart';
import 'package:gida_app/features/discover/presentation/widgets/nearby_bag_card.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/domain/order_history_summary.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:gida_app/features/profile/data/mock_notification_settings_repository.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/domain/location_preference.dart';
import 'package:gida_app/features/profile/presentation/providers/notification_settings_providers.dart';
import 'package:gida_app/features/profile/presentation/providers/user_providers.dart';
import 'package:gida_app/features/profile/presentation/widgets/impact_card.dart';
import 'package:gida_app/features/profile/presentation/widgets/settings_tile.dart';
import 'package:gida_app/main.dart';

import '../auth/fake_auth_repository.dart';

/// Konum izni verilmemiş gibi davranır (varsayılan Moda kullanılır).
class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

final _today = DateTime.now();
DateTime _now() => DateTime(_today.year, _today.month, _today.day, 15);

late MockBagRepository _bags;
late MockOrderRepository _orders;
late MockUserRepository _users;
late MockNotificationSettingsRepository _notifications;

Widget _app() => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(_now),
    mockBagRepositoryProvider.overrideWithValue(_bags),
    orderRepositoryProvider.overrideWithValue(_orders),
    userRepositoryProvider.overrideWithValue(_users),
    notificationSettingsRepositoryProvider.overrideWithValue(_notifications),
    locationServiceProvider.overrideWithValue(_NoLocation()),
  ],
  child: const GidaApp(),
);

/// Mock gecikmesini (300ms) ve sayfa geçişini bekler. Sonsuz animasyon
/// olmadığından `pumpAndSettle` biter; yine de önce süre ilerletilir.
Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

Future<void> _openProfile(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await _load(tester);
  await tester.tap(find.text('Profil'));
  await _load(tester);
}

/// Tembel kurulan listede ekran dışındaki öğeyi görünene kadar kaydırır.
Future<void> _scrollTo(WidgetTester tester, Finder finder) => tester
    .scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);

Future<void> _openTile(WidgetTester tester, String title) async {
  final tile = find.widgetWithText(SettingsTile, title);
  await _scrollTo(tester, tile);
  await tester.tap(tile);
  await _load(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Geri'));
  await _load(tester);
}

void main() {
  testWidgets('Supabase modunda "Ödeme yöntemleri" menüde yok', (tester) async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(binding.platformDispatcher.views.first.reset);
    await tester.pumpWidget(
      authApp(FakeAuthRepository(user: FakeAuthRepository.signedIn)),
    );
    await settle(tester);
    await tester.tap(find.text('Profil'));
    await settle(tester);

    expect(
      find.widgetWithText(SettingsTile, 'Kişisel bilgiler'),
      findsOneWidget,
    );
    expect(find.widgetWithText(SettingsTile, 'Ödeme yöntemleri'), findsNothing);
    expect(find.widgetWithText(SettingsTile, 'Konum'), findsOneWidget);
  });

  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    // Her test kendi verisiyle başlar.
    _bags = MockBagRepository(clock: _now);
    _orders = MockOrderRepository(bags: _bags, clock: _now);
    _users = MockUserRepository();
    _notifications = MockNotificationSettingsRepository();
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first.reset();
  });

  testWidgets('profil: başlık, etki kartları, gruplar, taşma yok', (
    tester,
  ) async {
    final expected = await tester.runAsync(
      () async => OrderHistorySummary.fromOrders(
        await MockOrderRepository(
          bags: MockBagRepository(delay: Duration.zero, clock: _now),
          delay: Duration.zero,
          clock: _now,
        ).getPastOrders(),
      ),
    );
    await _openProfile(tester);

    expect(find.text('DK'), findsOneWidget);
    expect(find.text('Deniz Kaya'), findsOneWidget);
    expect(find.text("Ekim 2026'dan beri üye"), findsOneWidget);
    expect(find.byTooltip('Kişisel bilgileri düzenle'), findsOneWidget);

    // Siparişlerim > Geçmiş'teki özetle aynı sayılar.
    expect(expected!.bagCount, greaterThan(0));
    final cards = tester.widgetList<ImpactCard>(find.byType(ImpactCard));
    expect(cards.map((c) => c.value), [
      '${expected.bagCount}',
      Formatters.price(expected.savings),
    ]);

    // Mock kullanıcı "Moda Fırını"nın sahibi.
    expect(find.text('İşletme moduna geç'), findsOneWidget);
    expect(find.text('•••• 4242'), findsOneWidget);
    expect(find.text('Moda, Kadıköy'), findsOneWidget);
    for (final tile in tester.widgetList(find.byType(SettingsTile))) {
      expect(
        tester.getSize(find.byWidget(tile)).height,
        greaterThanOrEqualTo(50),
      );
    }

    await tester.drag(find.byType(ListView), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(find.text('Çıkış yap'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('çıkış: onay diyaloğu, onaylanınca SnackBar', (tester) async {
    await _openProfile(tester);
    await _scrollTo(tester, find.text('Çıkış yap'));
    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    expect(find.text('Çıkış yapılsın mı?'), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Çıkış yap').last);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Çıkış yap'), findsOneWidget); // oturum açık kalır
    expect(await tester.runAsync(_users.getCurrentUser), isNotNull);
  });

  testWidgets('kişisel bilgiler: doğrulama ve kaydetme', (tester) async {
    await _openProfile(tester);
    await tester.tap(find.byTooltip('Kişisel bilgileri düzenle'));
    await _load(tester);

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));

    await tester.enterText(fields.at(0), '  ');
    await tester.enterText(fields.at(1), '0216 123 45 67');
    await tester.enterText(fields.at(2), 'deniz@');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(find.text('Ad soyad boş olamaz.'), findsOneWidget);
    expect(
      find.text('Geçerli bir cep telefonu gir (05xx xxx xx xx).'),
      findsOneWidget,
    );
    expect(find.text('Geçerli bir e-posta gir.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'ilker   Işık');
    await tester.enterText(fields.at(1), '0555 000 11 22');
    await tester.enterText(fields.at(2), 'ilker@example.com');
    await tester.tap(find.text('Kaydet'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Bilgilerin kaydedildi.'), findsOneWidget);

    final saved = await tester.runAsync(_users.getCurrentUser);
    expect(saved?.fullName, 'ilker Işık');
    expect(saved?.phone, '+90 555 000 11 22');

    await _back(tester);
    expect(find.text('ilker Işık'), findsOneWidget);
    expect(find.text('İI'), findsOneWidget);
  });

  testWidgets('hesap silme: açıklamalı onay, vazgeç ve sil', (tester) async {
    await _openProfile(tester);
    await _openTile(tester, 'Kişisel bilgiler');

    final deleteButton = find.widgetWithText(TextButton, 'Hesabımı sil');
    await tester.ensureVisible(deleteButton);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.text('Hesabın silinsin mi?'), findsOneWidget);
    expect(find.textContaining('Sipariş geçmişin'), findsOneWidget);
    expect(find.textContaining('geri alınamaz'), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(_users.getCurrentUser), isNotNull);

    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Hesabımı sil').last);
    await _load(tester);

    expect(await tester.runAsync(_users.getCurrentUser), isNull);
    expect(find.text('Hesabın silindi.'), findsOneWidget);
    expect(find.text('Oturum açık değil'), findsOneWidget);
  });

  testWidgets("konum seçimi Keşfet'teki mesafeyi ve başlığı değiştirir", (
    tester,
  ) async {
    /// İlk "Yakınındaki paketler" kartının mesafesi beklenen değerde mi:
    /// kartın paketinin [from]'a uzaklığı.
    void expectFirstCardDistanceFrom(GeoPoint from) {
      final card = find.byType(NearbyBagCard).first;
      final bag = tester.widget<NearbyBagCard>(card).bag;
      final expected = Formatters.distance(from.distanceKmTo(bag.location));
      expect(
        find.descendant(of: card, matching: find.textContaining(expected)),
        findsOneWidget,
        reason: '${bag.businessName}: $expected',
      );
    }

    await tester.pumpWidget(_app());
    await _load(tester);
    expect(find.text('Moda, Kadıköy'), findsOneWidget);
    expectFirstCardDistanceFrom(GeoPoint.moda);
    final firstFromModa = tester
        .widget<NearbyBagCard>(find.byType(NearbyBagCard).first)
        .bag;

    // Keşfet başlığındaki konum, Konum sayfasını açar.
    await tester.tap(find.bySemanticsLabel(RegExp('^Konumun:')));
    await _load(tester);
    expect(find.text('Mevcut konumumu kullan'), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('Mevcut konumumu kullan'),
          matching: find.byType(InkWell),
        ),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Göztepe'));
    await tester.pump();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await _back(tester);

    expect(find.text('Göztepe, Kadıköy'), findsOneWidget);
    expectFirstCardDistanceFrom(District.goztepe.location);
    // Sıralama da yeni konuma göre: en yakın paket değişti.
    final firstFromGoztepe = tester
        .widget<NearbyBagCard>(find.byType(NearbyBagCard).first)
        .bag;
    expect(firstFromGoztepe.id, isNot(firstFromModa.id));

    // Profil'deki Konum satırı da aynı adı gösterir.
    await tester.tap(find.text('Profil'));
    await _load(tester);
    expect(find.text('Göztepe, Kadıköy'), findsOneWidget);
  });

  testWidgets('bildirimler: varsayılanlar ve anahtar kaydı', (tester) async {
    await _openProfile(tester);
    await _openTile(tester, 'Bildirimler');

    bool switchValue(String title) => tester
        .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title))
        .value;
    expect(switchValue('Favori işletmemde paket çıkınca'), isTrue);
    expect(switchValue('Teslim saatinden 30 dk önce hatırlat'), isTrue);
    expect(switchValue('Kampanya ve duyurular'), isFalse);

    await tester.tap(find.text('Kampanya ve duyurular'));
    await tester.pump();
    expect(switchValue('Kampanya ve duyurular'), isTrue); // iyimser
    await tester.pump(const Duration(milliseconds: 300));
    final saved = await tester.runAsync(_notifications.getSettings);
    expect(saved?.campaigns, isTrue);
  });

  testWidgets('diğer alt sayfalar: ödeme, SSS, yasal', (tester) async {
    await _openProfile(tester);

    await _openTile(tester, 'Ödeme yöntemleri');
    expect(find.text('Kart •••• 4242'), findsOneWidget);
    await tester.tap(find.text('Kart ekle'));
    await tester.pump();
    expect(find.text('Yakında'), findsOneWidget);
    await _back(tester);

    await _openTile(tester, 'Yardım ve sık sorulanlar');
    expect(find.byType(ExpansionTile), findsNWidgets(7));
    expect(find.textContaining('2 saat öncesine'), findsNothing);
    await tester.tap(find.text('Ne zamana kadar iptal edebilirim?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 saat öncesine'), findsOneWidget);
    await _back(tester);

    await _openTile(tester, 'KVKK ve kullanım koşulları');
    expect(
      find.text(
        'Bu metin taslaktır, yayın öncesinde hukuki olarak hazırlanacaktır.',
      ),
      findsOneWidget,
    );
    await _back(tester);

    expect(find.text('KVKK ve kullanım koşulları'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
