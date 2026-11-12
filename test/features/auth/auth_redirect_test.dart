import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/features/profile/presentation/widgets/danger_text_button.dart';

import 'fake_auth_repository.dart';

void main() {
  testWidgets('oturum varsa doğrudan uygulama açılır (oturum hatırlanır)', (
    tester,
  ) async {
    final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
    await tester.pumpWidget(authApp(auth));
    await settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Hoş geldin'), findsNothing);
  });

  testWidgets('oturum yoksa giriş akışına yönlenir', (tester) async {
    await tester.pumpWidget(authApp(FakeAuthRepository()));
    await settle(tester);

    expect(find.text('Hoş geldin'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('çıkış yap: oturum kapanır, giriş ekranına döner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
    await tester.pumpWidget(authApp(auth));
    await settle(tester);

    await tester.tap(find.text('Profil'));
    await settle(tester);
    final signOut = find.widgetWithText(DangerTextButton, 'Çıkış yap');
    await tester.scrollUntilVisible(
      signOut,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(signOut);
    await settle(tester);
    // Onay diyaloğundaki buton.
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Çıkış yap'),
      ),
    );
    await settle(tester);

    expect(auth.signOutCalls, 1);
    expect(auth.currentUser, isNull);
    expect(find.text('Hoş geldin'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('girişten sonra çıkış ve yeniden giriş çalışır', (tester) async {
    final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
    await tester.pumpWidget(authApp(auth));
    await settle(tester);

    await auth.signOut();
    await settle(tester);
    expect(find.text('Hoş geldin'), findsOneWidget);

    await auth.verifyOtp('+905321234567', FakeAuthRepository.validCode);
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
