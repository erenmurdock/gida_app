import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_permission_status_provider.dart';
import 'package:gida_app/features/notifications/presentation/providers/notification_providers.dart';
import 'package:gida_app/features/profile/data/mock_notification_settings_repository.dart';
import 'package:gida_app/features/profile/presentation/notification_settings_screen.dart';
import 'package:gida_app/features/profile/presentation/providers/notification_settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Future<({FakePushService push, List<String> log, int Function() opened})> _pump(
  WidgetTester tester, {
  bool available = true,
  bool granted = false,
  bool asked = false,
  bool grantOnRequest = true,
}) async {
  SharedPreferences.setMockInitialValues({
    if (asked) 'notif_permission_asked': true,
  });
  final prefs = await SharedPreferences.getInstance();
  final log = <String>[];
  final push = FakePushService(
    available: available,
    granted: granted,
    grantOnRequest: grantOnRequest,
    log: log,
  );
  var opened = 0;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pushServiceProvider.overrideWithValue(push),
        deviceTokenRepositoryProvider.overrideWithValue(
          FakeDeviceTokenRepository(log: log),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
        appSettingsOpenerProvider.overrideWithValue(() async {
          opened++;
          return true;
        }),
        notificationSettingsRepositoryProvider.overrideWithValue(
          MockNotificationSettingsRepository(),
        ),
      ],
      child: const MaterialApp(home: NotificationSettingsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return (push: push, log: log, opened: () => opened);
}

void main() {
  testWidgets('push yoksa kart yok', (tester) async {
    await _pump(tester, available: false);
    expect(find.text('Bildirimler kapalı'), findsNothing);
  });

  testWidgets('izin verilmişse kart yok', (tester) async {
    await _pump(tester, granted: true);
    expect(find.text('Bildirimler kapalı'), findsNothing);
  });

  testWidgets('hiç sorulmadıysa "Bildirimleri aç" izin ister, token kaydeder', (
    tester,
  ) async {
    final h = await _pump(tester);
    expect(find.text('Bildirimler kapalı'), findsOneWidget);
    expect(find.text('Ayarları aç'), findsNothing);

    await tester.tap(find.text('Bildirimleri aç'));
    await tester.pumpAndSettle();

    expect(h.push.requestCalls, 1);
    expect(h.log, contains('register:tok-1'));
    expect(find.text('Bildirimler kapalı'), findsNothing);
    // Bağlamlı sheet sonradan tekrar sormasın.
    expect(
      (await SharedPreferences.getInstance()).getBool('notif_permission_asked'),
      isTrue,
    );
  });

  testWidgets('izin istemi reddedilirse kart kalır, "Ayarları aç" olur', (
    tester,
  ) async {
    final h = await _pump(tester, grantOnRequest: false);
    await tester.tap(find.text('Bildirimleri aç'));
    await tester.pumpAndSettle();

    expect(h.log.where((e) => e.startsWith('register')), isEmpty);
    expect(find.text('Bildirimler kapalı'), findsOneWidget);
    expect(find.text('Ayarları aç'), findsOneWidget);
  });

  testWidgets('daha önce soruldu ve izin yok → "Ayarları aç" ayarları açar', (
    tester,
  ) async {
    final h = await _pump(tester, asked: true);
    expect(find.text('Bildirimleri aç'), findsNothing);

    await tester.tap(find.text('Ayarları aç'));
    await tester.pumpAndSettle();
    expect(h.opened(), 1);
    expect(h.push.requestCalls, 0);
  });

  testWidgets('ayarlardan izin verilip dönülünce kart kalkar, token kaydolur', (
    tester,
  ) async {
    final h = await _pump(tester, asked: true);
    expect(find.text('Ayarları aç'), findsOneWidget);

    h.push.granted = true; // Kullanıcı sistem ayarlarından açtı.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Bildirimler kapalı'), findsNothing);
    expect(h.log, contains('register:tok-1'));
  });
}
