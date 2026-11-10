import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/turkish_text.dart';

void main() {
  group('TurkishText.fold', () {
    test('I → ı, İ → i', () {
      expect(TurkishText.fold('ISPANAK'), 'ıspanak');
      expect(TurkishText.fold('İSTANBUL'), 'istanbul');
      expect(TurkishText.fold('IŞIK'), 'ışık');
    });

    test('diğer Türkçe harfler', () {
      expect(TurkishText.fold('ÇĞÖŞÜ'), 'çğöşü');
      expect(TurkishText.fold('Poğaça'), 'poğaça');
    });

    test('uzunluk korunur', () {
      const text = 'İĞNE IŞIK Çörek';
      expect(TurkishText.fold(text).length, text.length);
    });
  });

  group('eşleşme', () {
    test('büyük/küçük harf duyarsız, Türkçe kurallarıyla', () {
      expect(TurkishText.containsWord('ıspanaklı börek', 'ıspanak'), isTrue);
      expect(
        TurkishText.containsWord(
          'ıspanaklı börek',
          TurkishText.words('ISPANAK').single,
        ),
        isTrue,
      );
      expect(
        TurkishText.containsWord(
          'İstanbul simidi',
          TurkishText.words('istanbul').single,
        ),
        isTrue,
      );
      // "ı" ile "i" karışmaz.
      expect(
        TurkishText.containsWord(
          'ıspanaklı börek',
          TurkishText.words('ispanak').single,
        ),
        isFalse,
      );
      expect(
        TurkishText.containsWord(
          'Kadife Sokak',
          TurkishText.words('KADIFE').single,
        ),
        isFalse,
      );
      expect(
        TurkishText.containsWord(
          'Kadife Sokak',
          TurkishText.words('KADİFE').single,
        ),
        isTrue,
      );
    });

    test('kelimelere bölme', () {
      expect(TurkishText.words('  Ekmek   POĞAÇA '), ['ekmek', 'poğaça']);
      expect(TurkishText.words('   '), isEmpty);
    });

    test('vurgu aralıkları sıralı ve birleşik', () {
      const text = 'Günün ekmek ve poğaçaları';
      expect(TurkishText.matches(text, 'POĞAÇA'), [(15, 21)]);
      expect(TurkishText.matches(text, 'poğaça ekmek'), [(6, 11), (15, 21)]);
      // Çakışan kelimeler birleşir.
      expect(TurkishText.matches(text, 'poğ ğaça'), [(15, 21)]);
      expect(TurkishText.matches('ekmek ekmek', 'ekmek'), [(0, 5), (6, 11)]);
      expect(TurkishText.matches(text, ''), isEmpty);
    });
  });
}
