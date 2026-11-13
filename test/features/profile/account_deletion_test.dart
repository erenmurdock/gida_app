import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/profile/data/account_deletion_mapper.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/data/supabase_user_repository.dart';
import 'package:gida_app/features/profile/domain/account_deletion_exception.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/fake_auth_repository.dart';
import '../auth/supabase_test_client.dart';

FunctionException _fn(int status, Object? details) =>
    FunctionException(status: status, details: details);

/// Edge Function'ın yanıt biçimi: `{code, message, detail}`.
Map<String, Object?> _body(String code, [Object? detail]) => {
  'code': code,
  'message': 'hata',
  'detail': detail,
};

/// Hesabı silince oturumu kapatan (Supabase gibi) sahte hesap deposu.
class _SigningOutUsers extends MockUserRepository {
  _SigningOutUsers(this.auth);

  final FakeAuthRepository auth;

  @override
  Future<void> deleteAccount() async {
    await super.deleteAccount();
    await auth.signOut();
  }
}

/// Silmeyi reddeden sahte hesap deposu.
class _RejectingUsers extends MockUserRepository {
  _RejectingUsers(this.error);

  final Object error;

  @override
  Future<void> deleteAccount() async => throw error;
}

void main() {
  group('GC kodlarının mesajlara eşlenmesi', () {
    test('GC002: aktif sipariş sayısı mesajda', () {
      final e = accountDeletionExceptionFromFunction(
        _fn(409, _body('GC002', {'aktif_siparis': 2})),
      );
      expect(e.kind, AccountDeletionKind.activeOrders);
      expect(e.count, 2);
      expect(e.message, contains('2 siparişin'));
      expect(e.message, contains('teslim al ya da iptal et'));
    });

    test('GC003: işletme sayısı mesajda', () {
      final e = accountDeletionExceptionFromFunction(
        _fn(409, _body('GC003', {'isletme_sayisi': 1})),
      );
      expect(e.kind, AccountDeletionKind.ownsBusiness);
      expect(e.count, 1);
      expect(e.message, contains('1 işletme'));
    });

    test('detay JSON metni olarak gelse de çözülür', () {
      final e = accountDeletionExceptionFromFunction(
        _fn(409, jsonEncode(_body('GC002', {'aktif_siparis': 3}))),
      );
      expect(e.kind, AccountDeletionKind.activeOrders);
      expect(e.count, 3);
    });

    test('detay eksik ya da bozuksa sayı söylenmez, mesaj yine anlaşılır', () {
      for (final details in [
        _body('GC002'),
        _body('GC002', 'bozuk'),
        _body('GC002', {'aktif_siparis': 'x'}),
      ]) {
        final e = accountDeletionExceptionFromFunction(_fn(409, details));
        expect(e.kind, AccountDeletionKind.activeOrders);
        expect(e.count, 0);
        expect(e.message, startsWith('Teslim bekleyen siparişin var.'));
      }
    });

    test('GC001, bilinmeyen kod ve gövdesiz hata genel mesaj verir', () {
      for (final details in [
        _body('GC001'),
        _body('silme_basarisiz'),
        _body('yapilandirma'),
        'düz metin',
        null,
      ]) {
        final e = accountDeletionExceptionFromFunction(_fn(500, details));
        expect(e.kind, AccountDeletionKind.failed);
        expect(e.message, 'Hesabın silinemedi. Tekrar dene.');
      }
    });
  });

  group('SupabaseUserRepository.deleteAccount', () {
    test(
      'Edge Function\'ı oturum token\'ıyla çağırır, yerel oturumu kapatır',
      () async {
        final fake = FakeSupabase((_) => jsonResponse({'ok': true}));
        await fake.signIn();
        final token = fake.client.auth.currentSession!.accessToken;
        final events = <AuthChangeEvent>[];
        final sub = fake.client.auth.onAuthStateChange.listen(
          (state) => events.add(state.event),
        );
        addTearDown(sub.cancel);

        await SupabaseUserRepository(fake.client).deleteAccount();
        await Future<void>.delayed(Duration.zero);

        final calls = fake.requests.where(
          (r) => r.url.path == '/functions/v1/delete-account',
        );
        expect(calls, hasLength(1));
        final call = calls.single;
        expect(call.method, 'POST');
        expect(call.url.path, '/functions/v1/delete-account');
        expect(call.headers['Authorization'], 'Bearer $token');
        expect(fake.client.auth.currentSession, isNull);
        expect(events, contains(AuthChangeEvent.signedOut));
      },
    );

    test('GC002 ve GC003 türlü istisna olur, oturum kapanmaz', () async {
      for (final (status, body, kind) in [
        (
          409,
          _body('GC002', {'aktif_siparis': 2}),
          AccountDeletionKind.activeOrders,
        ),
        (
          409,
          _body('GC003', {'isletme_sayisi': 1}),
          AccountDeletionKind.ownsBusiness,
        ),
        (401, _body('GC001'), AccountDeletionKind.failed),
        (500, _body('silme_basarisiz'), AccountDeletionKind.failed),
      ]) {
        final fake = FakeSupabase((_) => jsonResponse(body, status));
        await fake.signIn();

        await expectLater(
          SupabaseUserRepository(fake.client).deleteAccount(),
          throwsA(
            isA<AccountDeletionException>().having((e) => e.kind, 'kind', kind),
          ),
        );
        expect(fake.client.auth.currentSession, isNotNull);
      }
    });

    test('ağ hatası genel hata olur, oturum kapanmaz', () async {
      final fake = FakeSupabase(
        (_) => throw http.ClientException('bağlantı yok'),
      );
      await fake.signIn();

      await expectLater(
        SupabaseUserRepository(fake.client).deleteAccount(),
        throwsA(
          isA<AccountDeletionException>().having(
            (e) => e.kind,
            'kind',
            AccountDeletionKind.failed,
          ),
        ),
      );
      expect(fake.client.auth.currentSession, isNotNull);
    });
  });

  group('Hesap silme ekranı (Supabase modu)', () {
    Future<void> openPersonalInfo(
      WidgetTester tester,
      FakeAuthRepository auth,
      MockUserRepository users,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(authApp(auth, users: users));
      await settle(tester);
      await tester.tap(find.text('Profil'));
      await settle(tester);
      await tester.tap(find.byTooltip('Kişisel bilgileri düzenle'));
      await settle(tester);
    }

    testWidgets('"yakında" yok; onayla silinir, giriş ekranına dönülür', (
      tester,
    ) async {
      final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
      await openPersonalInfo(tester, auth, _SigningOutUsers(auth));
      expect(find.textContaining('yakında'), findsNothing);

      await tester.tap(find.text('Hesabımı sil'));
      await settle(tester);
      // Açıklamalı onay diyaloğu.
      expect(find.text('Hesabın silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Hesabımı sil').last);
      await settle(tester);

      expect(auth.signOutCalls, 1);
      expect(find.text('Hoş geldin'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    for (final (error, expected) in [
      (
        const AccountDeletionException(
          AccountDeletionKind.activeOrders,
          count: 2,
        ),
        'Teslim bekleyen 2 siparişin var.',
      ),
      (
        const AccountDeletionException(
          AccountDeletionKind.ownsBusiness,
          count: 1,
        ),
        'Tek sahibi olduğun 1 işletme var.',
      ),
      (
        const AccountDeletionException(AccountDeletionKind.failed),
        'Hesabın silinemedi. Tekrar dene.',
      ),
    ]) {
      testWidgets('reddedilince mesaj gösterilir, oturum açık kalır: '
          '${error.kind}', (tester) async {
        final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
        await openPersonalInfo(tester, auth, _RejectingUsers(error));

        await tester.tap(find.text('Hesabımı sil'));
        await settle(tester);
        await tester.tap(find.text('Hesabımı sil').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.textContaining(expected), findsOneWidget);
        expect(auth.signOutCalls, 0);
        expect(find.text('Kişisel bilgiler'), findsOneWidget);
      });
    }
  });
}
