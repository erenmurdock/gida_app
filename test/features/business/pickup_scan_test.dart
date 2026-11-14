import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:gida_app/features/business/data/mock_business_repository.dart';
import 'package:gida_app/features/business/presentation/providers/app_mode_providers.dart';
import 'package:gida_app/features/business/presentation/providers/business_providers.dart';
import 'package:gida_app/features/business/presentation/scanner/qr_camera.dart';
import 'package:gida_app/features/business/presentation/widgets/scan/pickup_code_input.dart';
import 'package:gida_app/features/orders/data/mock_order_repository.dart';
import 'package:gida_app/features/orders/domain/order_status.dart';
import 'package:gida_app/features/orders/presentation/providers/order_providers.dart';
import 'package:gida_app/main.dart';

class _NoLocation implements LocationService {
  @override
  Future<GeoPoint?> currentLocation() async => null;
}

/// Kamerayı taklit eder: [emit] okunan QR gibi davranır. Gerçek kamera
/// durunca okumaz; bu sahte kamera durmuşken de iletir ki ekranın kendi
/// tekrar korumasını da sınayalım.
class _FakeCamera implements QrCamera {
  _FakeCamera({bool permissionDenied = false})
    : state = ValueNotifier(
        QrCameraState(
          status: permissionDenied
              ? QrCameraStatus.permissionDenied
              : QrCameraStatus.running,
          torchAvailable: !permissionDenied,
        ),
      );

  final _codes = StreamController<String>.broadcast(sync: true);
  int starts = 0;
  int stops = 0;
  bool disposed = false;

  @override
  final ValueNotifier<QrCameraState> state;

  @override
  Stream<String> get codes => _codes.stream;

  void emit(String payload) => _codes.add(payload);

  @override
  Widget buildPreview(BuildContext context) =>
      const SizedBox.expand(key: ValueKey('sahte-kamera'));

  @override
  Future<void> start() async {
    starts++;
    if (state.value.status != QrCameraStatus.permissionDenied) {
      state.value = const QrCameraState(
        status: QrCameraStatus.running,
        torchAvailable: true,
      );
    }
  }

  @override
  Future<void> stop() async {
    stops++;
    state.value = const QrCameraState(status: QrCameraStatus.stopped);
  }

  @override
  Future<void> toggleTorch() async {
    state.value = QrCameraState(
      status: state.value.status,
      torchAvailable: true,
      torchOn: !state.value.torchOn,
    );
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(_codes.close());
  }
}

class _StartInBusinessMode extends AppModeNotifier {
  @override
  AppMode build() => const AppMode.business('biz-1');
}

final _today = DateTime.now();
DateTime _at(int hour, [int minute = 0]) =>
    DateTime(_today.year, _today.month, _today.day, hour, minute);

late DateTime _now;
late MockBusinessRepository _businesses;
late MockBagRepository _bags;
late MockOrderRepository _orders;
late _FakeCamera _camera;

void _setUpData({DateTime? now, bool permissionDenied = false}) {
  _now = now ?? _at(19, 30);
  _businesses = MockBusinessRepository(clock: () => _now);
  _bags = MockBagRepository(
    clock: () => _now,
    businessLookup: _businesses.currentBusiness,
  );
  _orders = MockOrderRepository(bags: _bags, clock: () => _now);
  _camera = _FakeCamera(permissionDenied: permissionDenied);
}

Widget _app({bool businessMode = true}) => ProviderScope(
  overrides: [
    clockProvider.overrideWithValue(() => _now),
    mockBusinessRepositoryProvider.overrideWithValue(_businesses),
    mockBagRepositoryProvider.overrideWithValue(_bags),
    orderRepositoryProvider.overrideWithValue(_orders),
    locationServiceProvider.overrideWithValue(_NoLocation()),
    mapTilesEnabledProvider.overrideWithValue(false),
    qrCameraFactoryProvider.overrideWithValue(() => _camera),
    if (businessMode) appModeProvider.overrideWith(_StartInBusinessMode.new),
  ],
  child: const GidaApp(),
);

Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 2; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }
}

Future<void> _openScanner(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await _load(tester);
  await tester.tap(find.text('Teslim et · QR okut'));
  await _load(tester);
  expect(find.text('Müşterinin QR kodunu çerçeveye hizala'), findsOneWidget);
}

Future<void> _enterCode(WidgetTester tester, String code) async {
  await tester.enterText(find.byKey(PickupCodeInput.fieldKey), code);
  await tester.pump();
}

FilledButton _verifyButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.ancestor(
    of: find.text('Kodu doğrula'),
    matching: find.byWidgetPredicate((w) => w is FilledButton),
  ),
);

String _mertQr() => _orders
    .ordersOfBusiness('biz-1')
    .firstWhere((o) => o.pickupCode == '418207')
    .qrPayload;

void main() {
  final haptics = <String>[];

  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    haptics.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      },
    );
  });
  tearDown(() {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first.reset();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });

  testWidgets('QR okununca teslim edilir; aynı QR tekrar işlenmez; panel '
      'güncellenir', (tester) async {
    _setUpData();
    await tester.pumpWidget(_app());
    await _load(tester);
    await tester.scrollUntilVisible(
      find.text('1 kişi · 1 paket'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('Teslim et · QR okut'));
    await _load(tester);
    expect(find.text('Teslim et'), findsOneWidget);
    expect(find.byTooltip('Feneri aç'), findsOneWidget);
    expect(find.text('QR okunmuyor mu? Kodu elle gir'), findsOneWidget);

    _camera.emit(_mertQr());
    await tester.pump();
    expect(_camera.stops, 1, reason: 'okununca tarama durur');
    // Aynı kod hemen yeniden okunsa da ikinci kez işlenmez.
    _camera.emit(_mertQr());
    await _load(tester);

    expect(find.text('Teslim edildi'), findsOneWidget);
    expect(find.text('Müşteri'), findsOneWidget);
    expect(find.text('Mert A.'), findsOneWidget);
    expect(find.text('1 paket'), findsOneWidget);
    expect(find.text('Ödeme alındı · ${Formatters.price(60)}'), findsOneWidget);
    expect(find.text('Müşteriye 1 paket ver.'), findsOneWidget);
    expect(find.textContaining('teslim edildi.'), findsNothing);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);

    final mert = _orders
        .ordersOfBusiness('biz-1')
        .firstWhere((o) => o.pickupCode == '418207');
    expect(mert.status, OrderStatus.teslimEdildi);
    expect(mert.pickedUpAt, _at(19, 30));

    // Panele dön: bekleyen kalmadı, Mert teslim edildi.
    await tester.tap(find.text('Panele dön'));
    await _load(tester);
    expect(find.text('Teslim et · QR okut'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('0 kişi · 0 paket'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      find.text('Mert A.'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Bekliyor'), findsNothing);
    expect(find.text('Teslim edildi'), findsNWidgets(2)); // Mert + Selin
    expect(_camera.disposed, isTrue);
  });

  testWidgets('elle kod: 6 hane dolmadan pasif, yapıştırma, doğrulama ve '
      'ikinci kez teslim edilemez', (tester) async {
    _setUpData();
    await _openScanner(tester);

    expect(_verifyButton(tester).onPressed, isNull);
    await _enterCode(tester, '41820');
    expect(_verifyButton(tester).onPressed, isNull);
    // Yapıştırılan boşluklu/fazla metin rakamlara indirgenir.
    await _enterCode(tester, 'Kod: 418 207');
    expect(
      tester
          .widget<TextField>(find.byKey(PickupCodeInput.fieldKey))
          .controller!
          .text,
      '418207',
    );
    expect(_verifyButton(tester).onPressed, isNotNull);
    // Silince bir önceki haneye döner.
    await _enterCode(tester, '41820');
    expect(_verifyButton(tester).onPressed, isNull);
    await _enterCode(tester, '418207');

    await tester.tap(find.text('Kodu doğrula'));
    await _load(tester);
    expect(find.text('Teslim edildi'), findsOneWidget);
    expect(find.text('Mert A.'), findsOneWidget);

    // Sonraki müşteri: taramaya döner, aynı kod artık reddedilir.
    final startsBefore = _camera.starts;
    await tester.tap(find.text('Sonraki müşteri'));
    await tester.pumpAndSettle();
    expect(_camera.starts, startsBefore + 1);
    expect(find.text('Müşterinin QR kodunu çerçeveye hizala'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(PickupCodeInput.fieldKey))
          .controller!
          .text,
      isEmpty,
    );

    await _enterCode(tester, '418207');
    await tester.tap(find.text('Kodu doğrula'));
    await _load(tester);
    expect(
      find.text("Bu sipariş saat 19:30'da teslim edildi."),
      findsOneWidget,
    );
    expect(find.text('Müşteriye 1 paket ver.'), findsNothing);
  });

  testWidgets('hata: kırmızı kutu, tarama sürer, aynı hatalı QR yok sayılır', (
    tester,
  ) async {
    _setUpData();
    await _openScanner(tester);

    _camera.emit('baska-bir-qr');
    await _load(tester);
    expect(find.text('Bu kodla bir sipariş bulunamadı.'), findsOneWidget);
    expect(_camera.state.value.status, QrCameraStatus.running);

    // Aynı hatalı QR kamerada kalsa da yeniden doğrulanmaz.
    final stops = _camera.stops;
    _camera.emit('baska-bir-qr');
    await tester.pump();
    expect(_camera.stops, stops);

    // Başka işletmenin (Bahariye Pastanesi, bag-2) siparişi.
    final other = (await tester.runAsync(
      () => _orders.createOrder('bag-2', 1),
    ))!;
    _camera.emit(other.qrPayload);
    await _load(tester);
    expect(find.text('Bu sipariş başka bir işletmeye ait.'), findsOneWidget);

    // Kutu kapatılabilir; ardından doğru QR teslim edilir.
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pump();
    expect(find.text('Bu sipariş başka bir işletmeye ait.'), findsNothing);
    _camera.emit(_mertQr());
    await _load(tester);
    expect(find.text('Müşteriye 1 paket ver.'), findsOneWidget);
  });

  testWidgets('teslim saati başlamadıysa uyarı ve onayla teslim', (
    tester,
  ) async {
    _setUpData(now: _at(15));
    await _openScanner(tester);

    await _enterCode(tester, '418207');
    await tester.tap(find.text('Kodu doğrula'));
    await _load(tester);
    expect(
      find.text('Teslim saati henüz başlamadı. Yine de teslim edilsin mi?'),
      findsOneWidget,
    );
    expect(
      _orders
          .ordersOfBusiness('biz-1')
          .firstWhere((o) => o.pickupCode == '418207')
          .status,
      OrderStatus.odendi,
    );
    // Uyarı açıkken kamera okumaz.
    expect(_camera.state.value.status, QrCameraStatus.stopped);

    await tester.tap(find.widgetWithText(FilledButton, 'Teslim et'));
    await _load(tester);
    expect(find.text('Müşteriye 1 paket ver.'), findsOneWidget);
  });

  testWidgets('kamera izni yoksa mesaj ve ayarlar; elle kod yine çalışır', (
    tester,
  ) async {
    _setUpData(permissionDenied: true);
    await tester.pumpWidget(_app());
    await _load(tester);
    await tester.tap(find.text('Teslim et · QR okut'));
    await _load(tester);

    expect(find.text('Kamera izni gerekli'), findsOneWidget);
    expect(find.text('Ayarları aç'), findsOneWidget);
    expect(find.byKey(const ValueKey('sahte-kamera')), findsNothing);
    expect(find.text('Müşterinin QR kodunu çerçeveye hizala'), findsNothing);
    expect(
      tester
          .getSize(
            find.ancestor(
              of: find.text('Ayarları aç'),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .height,
      greaterThanOrEqualTo(44),
    );

    await _enterCode(tester, '418207');
    await tester.tap(find.text('Kodu doğrula'));
    await _load(tester);
    expect(find.text('Müşteriye 1 paket ver.'), findsOneWidget);
  });

  testWidgets('dokunulabilir alanlar en az 44px', (tester) async {
    _setUpData();
    await _openScanner(tester);
    for (final tooltip in ['Geri', 'Feneri aç']) {
      final size = tester.getSize(find.byTooltip(tooltip));
      expect(size.width, greaterThanOrEqualTo(44), reason: tooltip);
      expect(size.height, greaterThanOrEqualTo(44), reason: tooltip);
    }
    expect(
      tester.getSize(find.byKey(PickupCodeInput.fieldKey)).height,
      greaterThanOrEqualTo(44),
    );

    await tester.tap(find.byTooltip('Feneri aç'));
    await tester.pump();
    expect(find.byTooltip('Feneri kapat'), findsOneWidget);

    await tester.tap(find.byTooltip('Geri'));
    await _load(tester);
    expect(find.text('Teslim et · QR okut'), findsOneWidget);
  });

  testWidgets('teslimden sonra müşteri tarafı: Aktif → Geçmiş, puanlama', (
    tester,
  ) async {
    // Müşteri (Deniz Kaya) 19:00'da bag-1'den sipariş vermiş.
    _setUpData(now: _at(19));
    final mine = (await tester.runAsync(
      () => _orders.createOrder('bag-1', 1),
    ))!;
    await tester.pumpWidget(_app());
    await _load(tester);

    await tester.tap(find.text('Teslim et · QR okut'));
    await _load(tester);
    _camera.emit(mine.qrPayload);
    await _load(tester);
    expect(find.text('Deniz K.'), findsOneWidget);

    await tester.tap(find.text('Panele dön'));
    await _load(tester);
    await tester.tap(find.text('Müşteri moduna geç'));
    await _load(tester);

    await tester.tap(find.text('Siparişlerim'));
    await _load(tester);
    expect(find.text('Aktif (0)'), findsOneWidget);
    await tester.tap(find.text('Geçmiş'));
    await _load(tester);
    expect(find.text('Moda Fırını'), findsWidgets);
    expect(find.text('Teslim alındı'), findsWidgets);
    expect(find.byTooltip('5 yıldız'), findsWidgets);
    expect(find.text('Paketi nasıl buldun?'), findsWidgets);
    expect(
      _orders
          .ordersOfBusiness('biz-1')
          .firstWhere((o) => o.id == mine.id)
          .status,
      OrderStatus.teslimEdildi,
    );
  });
}
