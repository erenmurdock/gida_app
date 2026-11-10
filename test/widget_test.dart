import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gida_app/main.dart';

void main() {
  testWidgets('Alt navigasyon sekmeler arasında geçiş yapar', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: GidaApp()));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Keşfet'), findsWidgets);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsNWidgets(3));
  });
}
