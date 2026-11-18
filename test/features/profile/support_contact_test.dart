import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/constants/support_constants.dart';
import 'package:gida_app/features/profile/data/support_contact.dart';
import 'package:gida_app/features/profile/presentation/help_screen.dart';

void main() {
  late List<String> clipboard;
  late List<Uri> launched;
  late bool launchResult;
  late bool launchThrows;

  setUp(() {
    clipboard = [];
    launched = [];
    launchResult = true;
    launchThrows = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pumpHelp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appVersionProvider.overrideWithValue(() async => '1.2.3 (45)'),
          platformLabelProvider.overrideWithValue(() async => 'Android 14'),
          mailLauncherProvider.overrideWithValue((uri) async {
            launched.add(uri);
            if (launchThrows) throw Exception('yok');
            return launchResult;
          }),
        ],
        child: const MaterialApp(home: HelpScreen()),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pump();
  }

  testWidgets('adres ve açıklama görünür', (tester) async {
    await pumpHelp(tester);
    expect(find.text('Bize ulaş'), findsOneWidget);
    expect(find.text(SupportConstants.email), findsOneWidget);
    expect(find.textContaining('1 iş günü'), findsOneWidget);
  });

  testWidgets('Kopyala panoya yazar ve SnackBar gösterir', (tester) async {
    await pumpHelp(tester);
    await tester.tap(find.text('Kopyala'));
    await tester.pump();
    expect(clipboard, [SupportConstants.email]);
    expect(find.text('Adres kopyalandı'), findsOneWidget);
  });

  testWidgets('E-posta gönder: mailto açılır, geri dönüş yok', (tester) async {
    await pumpHelp(tester);
    await tester.tap(find.text('E-posta gönder'));
    await tester.pump();
    expect(launched, hasLength(1));
    expect(launched.single.path, SupportConstants.email);
    expect(clipboard, isEmpty);
    expect(find.textContaining('açılamadı'), findsNothing);
  });

  testWidgets('açılamazsa adres kopyalanır ve SnackBar çıkar', (tester) async {
    launchResult = false;
    await pumpHelp(tester);
    await tester.tap(find.text('E-posta gönder'));
    await tester.pump();
    expect(clipboard, [SupportConstants.email]);
    expect(
      find.text('E-posta uygulaması açılamadı, adres kopyalandı'),
      findsOneWidget,
    );
  });

  testWidgets('açıcı istisna fırlatırsa da geri dönüş çalışır', (tester) async {
    launchThrows = true;
    await pumpHelp(tester);
    await tester.tap(find.text('E-posta gönder'));
    await tester.pump();
    expect(clipboard, [SupportConstants.email]);
    expect(
      find.text('E-posta uygulaması açılamadı, adres kopyalandı'),
      findsOneWidget,
    );
  });

  test('mailto: adres, konu ve gövde doğru; kişisel veri yok', () {
    final uri = buildSupportMailto(
      appVersion: '1.2.3 (45)',
      platform: 'Android 14',
    );
    expect(uri.scheme, 'mailto');
    expect(uri.path, SupportConstants.email);
    expect(uri.queryParameters['subject'], 'Destek talebi');
    final body = uri.queryParameters['body']!;
    expect(body, startsWith('\n\n\n'));
    // Boşluk '+' değil %20.
    expect(uri.toString(), isNot(contains('+')));
    final lines = body
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.startsWith('-'))
        .toList();
    expect(lines, [
      'Teknik bilgi (lütfen silme)',
      'Uygulama sürümü: 1.2.3 (45)',
      'Platform: Android 14',
    ]);
  });
}
