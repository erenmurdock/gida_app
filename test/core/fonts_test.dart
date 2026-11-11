import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/theme/app_theme.dart';

/// Nunito uygulamaya gömülü: pubspec'te tanımlı dosyalar pakette olmalı ve
/// tema bu aileyi kullanmalı (ağdan font indirilmez).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('gömülü ağırlıklar yüklenebilir', () async {
    final loader = FontLoader(AppTheme.fontFamily);
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      final data = await rootBundle.load('assets/fonts/Nunito-$name.ttf');
      expect(data.lengthInBytes, greaterThan(100000), reason: name);
      loader.addFont(Future.value(data));
    }
    await loader.load();
  });

  test('OFL lisansı pakette', () async {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    expect(license, contains('SIL Open Font License, Version 1.1'));
    expect(license, contains('Nunito'));
  });

  test('tema tüm metin stillerinde Nunito kullanır', () {
    final textTheme = AppTheme.light.textTheme;
    for (final style in [
      textTheme.bodyMedium,
      textTheme.titleLarge,
      textTheme.labelLarge,
      textTheme.headlineSmall,
    ]) {
      expect(style?.fontFamily, AppTheme.fontFamily);
    }
  });
}
