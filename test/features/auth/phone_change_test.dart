import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/auth/data/supabase_auth_repository.dart';
import 'package:gida_app/features/auth/domain/auth_failure.dart';
import 'package:gida_app/features/auth/presentation/widgets/code_field.dart';
import 'package:gida_app/features/auth/presentation/widgets/phone_field.dart';
import 'package:gida_app/features/profile/data/mock_user_repository.dart';
import 'package:gida_app/features/profile/domain/app_user.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_auth_repository.dart';
import 'supabase_test_client.dart';

/// Telefonu sonradan değişebilen sahte hesap deposu (sunucu trigger'ı yerine).
class _Users extends MockUserRepository {
  _Users()
    : super(
        user: AppUser(
          id: 'u-1',
          fullName: 'Ece Yıldız',
          phone: '+90 532 123 45 67',
          email: '',
          memberSince: DateTime(2026, 11, 12),
        ),
      );

  String? phone;
  int reads = 0;

  @override
  Future<AppUser?> getCurrentUser() async {
    reads++;
    final user = await super.getCurrentUser();
    return phone == null ? user : user?.copyWith(phone: phone);
  }
}

void main() {
  group('SupabaseAuthRepository: telefon değiştirme', () {
    test('requestPhoneChange: PUT /user, yeni numara E.164', () async {
      final fake = FakeSupabase(
        (_) => jsonResponse(FakeSupabase.sessionJson()['user']),
      );
      await fake.signIn();

      await SupabaseAuthRepository(fake.client)
          .requestPhoneChange('+905551112233');

      final call = fake.requests.single;
      expect(call.method, 'PUT');
      expect(call.url.path, '/auth/v1/user');
      expect(jsonDecode(call.body), containsPair('phone', '+905551112233'));
    });

    test('verifyPhoneChange: type phone_change ile doğrular', () async {
      final fake = FakeSupabase(
        (_) => jsonResponse(FakeSupabase.sessionJson(phone: '905551112233')),
      );
      await fake.signIn();

      await SupabaseAuthRepository(fake.client)
          .verifyPhoneChange('+905551112233', '123456');

      final call = fake.requests.single;
      expect(call.method, 'POST');
      expect(call.url.path, '/auth/v1/verify');
      expect(
        jsonDecode(call.body),
        allOf(
          containsPair('type', 'phone_change'),
          containsPair('phone', '+905551112233'),
          containsPair('token', '123456'),
        ),
      );
    });

    test('hatalar Türkçe mesajlı AuthFailure olur', () async {
      for (final (status, code, kind) in [
        (422, 'phone_exists', AuthFailureKind.phoneInUse),
        (403, 'otp_expired', AuthFailureKind.expiredCode),
        (429, 'over_sms_send_rate_limit', AuthFailureKind.tooManyRequests),
        (422, 'validation_failed', AuthFailureKind.invalidPhone),
      ]) {
        final fake = FakeSupabase(
          (_) => jsonResponse({
            'code': status,
            'error_code': code,
            'msg': 'hata',
          }, status),
        );
        await fake.signIn();
        final repo = SupabaseAuthRepository(fake.client);

        for (final call in [
          () => repo.requestPhoneChange('+905551112233'),
          () => repo.verifyPhoneChange('+905551112233', '123456'),
        ]) {
          await expectLater(
            call(),
            throwsA(isA<AuthFailure>().having((f) => f.kind, 'kind', kind)),
          );
        }
      }
    });

    test('ağ hatası: network', () async {
      final fake = FakeSupabase(
        (_) => throw AuthRetryableFetchException(message: 'yok'),
      );
      await fake.signIn();

      await expectLater(
        SupabaseAuthRepository(fake.client).requestPhoneChange('+905551112233'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.kind,
            'kind',
            AuthFailureKind.network,
          ),
        ),
      );
    });

    test('numara başka hesapta: mesaj açık', () {
      expect(
        const AuthFailure(AuthFailureKind.phoneInUse).message,
        'Bu numara başka bir hesapta kayıtlı. Farklı bir numara dene.',
      );
    });
  });

  group('Telefon değiştirme akışı', () {
    late FakeAuthRepository auth;
    late _Users users;

    Future<void> openChangeScreen(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
      users = _Users();
      await tester.pumpWidget(authApp(auth, users: users));
      await settle(tester);
      await tester.tap(find.text('Profil'));
      await settle(tester);
      await tester.tap(find.byTooltip('Kişisel bilgileri düzenle'));
      await settle(tester);
      await tester.tap(find.text('Numarayı değiştir'));
      await settle(tester);
    }

    Future<void> enterNewPhone(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(PhoneField), text);
      await tester.tap(find.text('Kod gönder'));
      await settle(tester);
    }

    testWidgets('profilde "yakında" notu yok, değiştir bağlantısı var', (
      tester,
    ) async {
      await openChangeScreen(tester);
      expect(find.text('Yeni numaran'), findsOneWidget);
      expect(find.textContaining('yakında'), findsNothing);
    });

    testWidgets('yeni numaraya kod gider, doğrulanınca profil yeniden okunur', (
      tester,
    ) async {
      await openChangeScreen(tester);
      final readsBefore = users.reads;

      await enterNewPhone(tester, '0555 111 22 33');
      expect(auth.phoneChangeSentTo, ['+905551112233']);
      // Giriş akışında SMS gönderilmez.
      expect(auth.sentTo, isEmpty);
      expect(find.text('Kodu gir'), findsOneWidget);
      expect(find.textContaining('+90 555 111 22 33'), findsOneWidget);

      auth.onPhoneChanged = (e164) => users.phone = '+90 555 111 22 33';
      await tester.enterText(
        find.byType(CodeField),
        FakeAuthRepository.validCode,
      );
      await settle(tester);
      expect(auth.phoneChangeVerified, ['+905551112233']);
      expect(users.reads, greaterThan(readsBefore));
      // Kişisel bilgiler'e dönüldü; yeni numara görünür.
      expect(find.text('Kişisel bilgiler'), findsOneWidget);
      expect(find.text('Kodu gir'), findsNothing);
      expect(find.text('+90 555 111 22 33'), findsOneWidget);
      expect(find.text('Telefon numaran güncellendi.'), findsOneWidget);
    });

    testWidgets('numara başka hesapta: hata, kod ekranına geçilmez', (
      tester,
    ) async {
      await openChangeScreen(tester);
      auth.phoneChangeSendFailure = const AuthFailure(
        AuthFailureKind.phoneInUse,
      );

      await enterNewPhone(tester, '5551112233');

      expect(
        find.text(
          'Bu numara başka bir hesapta kayıtlı. Farklı bir numara dene.',
        ),
        findsOneWidget,
      );
      expect(find.text('Kodu gir'), findsNothing);
    });

    testWidgets('mevcut numara girilirse SMS gönderilmez', (tester) async {
      await openChangeScreen(tester);

      await enterNewPhone(tester, '532 123 45 67');

      expect(find.text('Bu numara zaten hesabında kayıtlı.'), findsOneWidget);
      expect(auth.phoneChangeSentTo, isEmpty);
    });

    testWidgets('geçersiz numara SMS göndermez', (tester) async {
      await openChangeScreen(tester);

      await enterNewPhone(tester, '4551112233');

      expect(
        find.text('Geçerli bir cep telefonu gir (5XX XXX XX XX).'),
        findsOneWidget,
      );
      expect(auth.phoneChangeSentTo, isEmpty);
    });

    for (final (kind, message) in [
      (
        AuthFailureKind.expiredCode,
        'Kod hatalı ya da süresi geçmiş. Yeni kod isteyebilirsin.',
      ),
      (
        AuthFailureKind.tooManyRequests,
        'Çok fazla deneme yaptın. Biraz bekleyip tekrar dene.',
      ),
      (
        AuthFailureKind.network,
        'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
      ),
    ]) {
      testWidgets('kod doğrulama hatası: $kind', (tester) async {
        await openChangeScreen(tester);
        await enterNewPhone(tester, '5551112233');
        auth.phoneChangeVerifyFailure = AuthFailure(kind);

        await tester.enterText(find.byType(CodeField), '123456');
        await settle(tester);

        expect(find.text(message), findsOneWidget);
        expect(find.text('Kodu gir'), findsOneWidget);
        expect(auth.phoneChangeVerified, isEmpty);
      });
    }

    testWidgets('yanlış kod: mesaj, alan temizlenir; numara değişmez', (
      tester,
    ) async {
      await openChangeScreen(tester);
      await enterNewPhone(tester, '5551112233');

      await tester.enterText(find.byType(CodeField), '000000');
      await settle(tester);

      expect(find.text('000000'), findsNothing);
      expect(
        find.textContaining('Kod hatalı ya da süresi geçmiş'),
        findsOneWidget,
      );
      expect(auth.phoneChangeVerified, isEmpty);
    });

    testWidgets('yeniden gönder: 60 sn sonra etkin, aynı numaraya gider', (
      tester,
    ) async {
      await openChangeScreen(tester);
      await enterNewPhone(tester, '5551112233');

      expect(find.text('Yeni kod için 60 sn bekle'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      await tester.tap(find.text('Kodu tekrar gönder'));
      await tester.pump();
      await tester.pump();

      expect(auth.phoneChangeSentTo, ['+905551112233', '+905551112233']);
      expect(find.text('Yeni kod için 60 sn bekle'), findsOneWidget);
    });

    testWidgets('"Numarayı değiştir" numara ekranına döner', (tester) async {
      await openChangeScreen(tester);
      await enterNewPhone(tester, '5551112233');

      await tester.tap(find.text('Numarayı değiştir'));
      await settle(tester);

      expect(find.text('Yeni numaran'), findsOneWidget);
    });
  });
}
