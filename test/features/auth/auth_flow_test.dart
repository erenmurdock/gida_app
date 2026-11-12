import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/auth/domain/auth_failure.dart';
import 'package:gida_app/features/auth/presentation/widgets/code_field.dart';
import 'package:gida_app/features/auth/presentation/widgets/phone_field.dart';

import 'fake_auth_repository.dart';

Future<void> _enterPhone(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(PhoneField), text);
  await tester.tap(find.text('Kod gönder'));
  await settle(tester);
}

void main() {
  group('Telefon ekranı', () {
    testWidgets('oturum yoksa giriş ekranı açılır', (tester) async {
      await tester.pumpWidget(authApp(FakeAuthRepository()));
      await settle(tester);

      expect(find.text('Hoş geldin'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('geçersiz numarada hata gösterir, SMS göndermez', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await tester.pumpWidget(authApp(auth));
      await settle(tester);

      await _enterPhone(tester, '4321234567'); // 5 ile başlamıyor
      expect(
        find.text('Geçerli bir cep telefonu gir (5XX XXX XX XX).'),
        findsOneWidget,
      );
      await _enterPhone(tester, '532 12'); // eksik
      expect(
        find.text('Geçerli bir cep telefonu gir (5XX XXX XX XX).'),
        findsOneWidget,
      );
      expect(auth.sentTo, isEmpty);
      expect(find.text('Kodu gir'), findsNothing);
    });

    testWidgets('numara biçimlenir ve E.164 olarak gönderilir', (tester) async {
      final auth = FakeAuthRepository();
      await tester.pumpWidget(authApp(auth));
      await settle(tester);

      await tester.enterText(find.byType(PhoneField), '05321234567');
      await tester.pump();
      expect(find.text('532 123 45 67'), findsOneWidget);

      await tester.tap(find.text('Kod gönder'));
      await settle(tester);

      expect(auth.sentTo, ['+905321234567']);
      expect(find.text('Kodu gir'), findsOneWidget);
      expect(find.textContaining('+90 532 123 45 67'), findsOneWidget);
    });

    testWidgets('SMS gönderilemezse hata mesajı görünür', (tester) async {
      final auth = FakeAuthRepository()
        ..sendFailure = const AuthFailure(AuthFailureKind.tooManyRequests);
      await tester.pumpWidget(authApp(auth));
      await settle(tester);

      await _enterPhone(tester, '5321234567');

      expect(
        find.text('Çok fazla deneme yaptın. Biraz bekleyip tekrar dene.'),
        findsOneWidget,
      );
      expect(find.text('Kodu gir'), findsNothing);
    });
  });

  group('Kod ekranı', () {
    Future<FakeAuthRepository> openCodeScreen(
      WidgetTester tester, {
      FakeAuthRepository? auth,
    }) async {
      auth ??= FakeAuthRepository();
      await tester.pumpWidget(authApp(auth));
      await settle(tester);
      await _enterPhone(tester, '5321234567');
      return auth;
    }

    testWidgets('yanlış kod: mesaj gösterir, alan temizlenir', (tester) async {
      await openCodeScreen(tester);

      await tester.enterText(find.byType(CodeField), '000000');
      await settle(tester);

      expect(
        find.text('Kod yanlış. Kontrol edip tekrar dene.'),
        findsOneWidget,
      );
      expect(find.text('000000'), findsNothing);
      expect(find.text('Kodu gir'), findsOneWidget);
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
      testWidgets('hata: $kind', (tester) async {
        final auth = await openCodeScreen(tester);
        auth.verifyFailure = AuthFailure(kind);

        await tester.enterText(find.byType(CodeField), '123456');
        await settle(tester);

        expect(find.text(message), findsOneWidget);
      });
    }

    testWidgets('doğru kod: oturum açılır, uygulama açılır', (tester) async {
      await openCodeScreen(tester);

      await tester.enterText(
        find.byType(CodeField),
        FakeAuthRepository.validCode,
      );
      await settle(tester);

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Kodu gir'), findsNothing);
    });

    testWidgets('yeniden gönder: 60 sn geri sayım, sonra etkin', (
      tester,
    ) async {
      final auth = await openCodeScreen(tester);

      expect(find.text('Kodu tekrar gönder'), findsNothing);
      expect(find.text('Yeni kod için 60 sn bekle'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Yeni kod için 59 sn bekle'), findsOneWidget);

      await tester.pump(const Duration(seconds: 58));
      expect(find.text('Yeni kod için 1 sn bekle'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Kodu tekrar gönder'), findsOneWidget);

      await tester.tap(find.text('Kodu tekrar gönder'));
      await tester.pump();
      await tester.pump();

      expect(auth.sentTo, ['+905321234567', '+905321234567']);
      expect(find.text('Yeni kod için 60 sn bekle'), findsOneWidget);
    });

    testWidgets('numarayı değiştir telefon ekranına döner', (tester) async {
      await openCodeScreen(tester);

      await tester.tap(find.text('Numarayı değiştir'));
      await settle(tester);

      expect(find.text('Hoş geldin'), findsOneWidget);
    });
  });

  group('Ad ekranı', () {
    testWidgets('ad boşsa "Adın ne?" açılır; kaydedince uygulamaya geçer', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await tester.pumpWidget(authApp(auth, users: newUserRepository()));
      await settle(tester);
      await _enterPhone(tester, '5321234567');
      await tester.enterText(
        find.byType(CodeField),
        FakeAuthRepository.validCode,
      );
      await settle(tester);

      expect(find.text('Adın ne?'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      // Boş ad kabul edilmez.
      await tester.tap(find.text('Devam et'));
      await tester.pump();
      expect(find.text('Ad soyad boş olamaz.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Ece Yıldız');
      await tester.tap(find.text('Devam et'));
      await settle(tester);

      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.tap(find.text('Profil'));
      await settle(tester);
      expect(find.text('Ece Yıldız'), findsOneWidget);
    });
  });
}
