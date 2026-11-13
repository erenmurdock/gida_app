import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

void main() {
  testWidgets('Supabase modunda telefon formda kilitli; değiştirme ve hesap '
      'silme ayrı akışlarla açık', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = FakeAuthRepository(user: FakeAuthRepository.signedIn);
    await tester.pumpWidget(authApp(auth, users: phoneOnlyUserRepository()));
    await settle(tester);

    await tester.tap(find.text('Profil'));
    await settle(tester);
    await tester.tap(find.byTooltip('Kişisel bilgileri düzenle'));
    await settle(tester);

    final fields = tester.widgetList<TextField>(find.byType(TextField));
    // Ad soyad düzenlenebilir; telefon kilitli; e-posta yok (telefonla giriş).
    expect(fields.length, 2);
    expect(fields.first.enabled, isTrue);
    expect(fields.last.enabled, isFalse);
    expect(find.text('+90 532 123 45 67'), findsOneWidget);
    expect(find.text('E-posta'), findsNothing);

    expect(find.text('Numarayı değiştir'), findsOneWidget);
    expect(find.text('Hesabımı sil'), findsOneWidget);
    expect(find.textContaining('yakında'), findsNothing);
  });
}
