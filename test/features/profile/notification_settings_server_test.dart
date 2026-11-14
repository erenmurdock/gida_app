import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:gida_app/core/config/app_config.dart';
import 'package:gida_app/core/supabase/supabase_providers.dart';
import 'package:gida_app/features/profile/data/mock_notification_settings_repository.dart';
import 'package:gida_app/features/profile/data/notification_settings_repository.dart';
import 'package:gida_app/features/profile/data/supabase_notification_settings_repository.dart';
import 'package:gida_app/features/profile/domain/notification_settings.dart';
import 'package:gida_app/features/profile/presentation/notification_settings_screen.dart';
import 'package:gida_app/features/profile/presentation/providers/notification_settings_providers.dart';

import '../auth/supabase_test_client.dart';

SupabaseNotificationSettingsRepository _repo(FakeSupabase fake) =>
    SupabaseNotificationSettingsRepository(
      fake.client,
      currentUserId: () => FakeSupabase.userId,
    );

void main() {
  group('SupabaseNotificationSettingsRepository', () {
    test('satır yoksa iki tercih de açık', () async {
      final fake = FakeSupabase((_) => jsonResponse(null, 200));
      final s = await _repo(fake).getSettings();
      expect(s.favoriteNewBag, isTrue);
      expect(s.pickupReminder, isTrue);
      final url = fake.requests.single.url;
      expect(url.path, endsWith('/notification_settings'));
      expect(url.queryParameters['user_id'], 'eq.${FakeSupabase.userId}');
      expect(url.queryParameters['select'], contains('paket_cikti'));
    });

    test('satırdaki değerleri okur', () async {
      final fake = FakeSupabase(
        (_) => jsonResponse({'paket_cikti': false, 'teslim_hatirlatma': true}),
      );
      final s = await _repo(fake).getSettings();
      expect(s.favoriteNewBag, isFalse);
      expect(s.pickupReminder, isTrue);
    });

    const settings = NotificationSettings(
      favoriteNewBag: false,
      pickupReminder: true,
      campaigns: true,
    );
    final row = [
      {'user_id': FakeSupabase.userId},
    ];

    void expectNoUpsert(http.Request r) {
      expect(r.url.queryParameters.containsKey('on_conflict'), isFalse);
      expect(r.headers['Prefer'] ?? '', isNot(contains('merge-duplicates')));
    }

    test('satır varsa yalnızca update gider (gövdede user_id yok)', () async {
      final fake = FakeSupabase((_) => jsonResponse(row));
      await _repo(fake).saveSettings(settings);
      final r = fake.requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.queryParameters['user_id'], 'eq.${FakeSupabase.userId}');
      expectNoUpsert(r);
      expect(jsonDecode(r.body), {
        'paket_cikti': false,
        'teslim_hatirlatma': true,
      });
      expect(r.headers['Prefer'], contains('return=representation'));
    });

    test('satır yoksa update boş döner, insert gider', () async {
      final fake = FakeSupabase(
        (r) => r.method == 'PATCH' ? jsonResponse([]) : http.Response('', 201),
      );
      await _repo(fake).saveSettings(settings);
      expect(fake.requests.map((r) => r.method), ['PATCH', 'POST']);
      final insert = fake.requests.last;
      expectNoUpsert(insert);
      expect(jsonDecode(insert.body), {
        'user_id': FakeSupabase.userId,
        'paket_cikti': false,
        'teslim_hatirlatma': true,
      });
    });

    test('insert 23505 verirse bir kez daha update denenir', () async {
      var patches = 0;
      final fake = FakeSupabase((r) {
        if (r.method == 'PATCH') {
          return jsonResponse(patches++ == 0 ? [] : row);
        }
        return jsonResponse({'code': '23505', 'message': 'dup'}, 409);
      });
      await _repo(fake).saveSettings(settings);
      expect(fake.requests.map((r) => r.method), ['PATCH', 'POST', 'PATCH']);
      expectNoUpsert(fake.requests.last);
    });

    test('insert başka hata verirse failure olur', () async {
      final fake = FakeSupabase(
        (r) => r.method == 'PATCH'
            ? jsonResponse([])
            : jsonResponse({'code': '42501', 'message': 'x'}, 403),
      );
      await expectLater(
        _repo(fake).saveSettings(settings),
        throwsA(isA<NotificationSettingsFailure>()),
      );
      expect(fake.requests.length, 2);
    });

    test('sunucu hatası NotificationSettingsFailure olur', () async {
      final fake = FakeSupabase(
        (_) => jsonResponse({'code': '42501', 'message': 'x'}, 403),
      );
      await expectLater(
        _repo(fake).saveSettings(const NotificationSettings()),
        throwsA(isA<NotificationSettingsFailure>()),
      );
      await expectLater(
        _repo(fake).getSettings(),
        throwsA(isA<NotificationSettingsFailure>()),
      );
    });

    test('oturum yoksa failure, ağa çıkmaz', () async {
      final fake = FakeSupabase((_) => jsonResponse(null));
      final repo = SupabaseNotificationSettingsRepository(
        fake.client,
        currentUserId: () => null,
      );
      await expectLater(
        repo.getSettings(),
        throwsA(isA<NotificationSettingsFailure>()),
      );
      expect(fake.requests, isEmpty);
    });
  });

  group('ekran', () {
    Future<void> pump(
      WidgetTester tester, {
      required NotificationSettingsRepository repo,
      bool supabase = false,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationSettingsRepositoryProvider.overrideWithValue(repo),
            if (supabase)
              dataSourceProvider.overrideWithValue(DataSource.supabase),
          ],
          child: const MaterialApp(home: NotificationSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('mock modda kampanya satırı var', (tester) async {
      await pump(tester, repo: MockNotificationSettingsRepository());
      expect(find.text('Kampanya ve duyurular'), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(3));
    });

    testWidgets('Supabase modunda kampanya satırı yok', (tester) async {
      await pump(
        tester,
        repo: MockNotificationSettingsRepository(),
        supabase: true,
      );
      expect(find.text('Kampanya ve duyurular'), findsNothing);
      expect(find.byType(Switch), findsNWidgets(2));
      // Uyarı kartı yalnızca push varken çıkar.
      expect(find.text('Bildirimler kapalı'), findsNothing);
    });

    testWidgets('kayıt hatasında anahtar geri alınır ve SnackBar çıkar', (
      tester,
    ) async {
      final repo = _FailingRepository();
      await pump(tester, repo: repo, supabase: true);
      final first = find.byType(Switch).first;
      expect(tester.widget<Switch>(first).value, isTrue);

      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(first).value, isTrue);
      expect(find.text('Sunucu reddetti.'), findsOneWidget);
      expect(repo.saved, 1);
    });

    testWidgets('başarılı kayıt anahtarı değiştirir', (tester) async {
      final repo = _FailingRepository(fail: false);
      await pump(tester, repo: repo, supabase: true);
      final first = find.byType(Switch).first;
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(first).value, isFalse);
      expect(repo.last?.favoriteNewBag, isFalse);
    });
  });
}

class _FailingRepository extends MockNotificationSettingsRepository {
  _FailingRepository({this.fail = true});

  final bool fail;
  int saved = 0;
  NotificationSettings? last;

  @override
  Future<void> saveSettings(NotificationSettings settings) async {
    saved++;
    last = settings;
    if (fail) {
      throw const NotificationSettingsFailure('Sunucu reddetti.');
    }
    await super.saveSettings(settings);
  }
}
