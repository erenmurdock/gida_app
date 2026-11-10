import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/formatters.dart';
import 'package:gida_app/core/utils/turkish_text.dart';
import 'package:gida_app/features/profile/domain/app_user.dart';
import 'package:gida_app/features/profile/domain/profile_validators.dart';

void main() {
  group('baş harfler', () {
    test('ad ve soyadın ilk harfleri', () {
      expect(initialsOf('Deniz Kaya'), 'DK');
      expect(initialsOf('deniz kaya'), 'DK');
    });

    test('ikiden fazla kelimede ilk ve son', () {
      expect(initialsOf('Ali Can Yılmaz'), 'AY');
    });

    test('Türkçe büyük harf: i → İ, ı → I', () {
      expect(initialsOf('ilker ışık'), 'İI');
      expect(initialsOf('Özge Çelik'), 'ÖÇ');
    });

    test('tek kelime, fazla boşluk, boş ad', () {
      expect(initialsOf('Ece'), 'E');
      expect(initialsOf('  Deniz   Kaya  '), 'DK');
      expect(initialsOf('   '), '?');
      expect(initialsOf(''), '?');
    });

    test('AppUser.initials', () {
      final user = AppUser(
        id: 'u',
        fullName: 'Deniz Kaya',
        phone: '+90 532 123 45 67',
        email: 'a@b.co',
        memberSince: DateTime(2026, 10, 3),
      );
      expect(user.initials, 'DK');
    });

    test('TurkishText.upper', () {
      expect(TurkishText.upper('istanbul ılık'), 'İSTANBUL ILIK');
    });
  });

  group('üyelik tarihi', () {
    test('Türkçe ay adı ve yıl', () {
      expect(
        Formatters.memberSince(DateTime(2026, 10, 3)),
        "Ekim 2026'dan beri üye",
      );
      expect(
        Formatters.memberSince(DateTime(2026, 2, 28)),
        "Şubat 2026'dan beri üye",
      );
    });

    test('ek, yılın okunuşuna uyar', () {
      String suffix(int year) =>
          Formatters.memberSince(DateTime(year)).split("'")[1].split(' ')[0];
      expect(suffix(2021), 'den'); // bir
      expect(suffix(2023), 'ten'); // üç
      expect(suffix(2025), 'ten'); // beş
      expect(suffix(2026), 'dan'); // altı
      expect(suffix(2027), 'den'); // yedi
      expect(suffix(2029), 'dan'); // dokuz
      expect(suffix(2030), 'dan'); // otuz
      expect(suffix(2040), 'tan'); // kırk
      expect(suffix(2070), 'ten'); // yetmiş
      expect(suffix(2000), 'den'); // bin
      expect(suffix(2100), 'den'); // yüz
    });
  });

  group('form doğrulamaları', () {
    test('ad soyad boş olamaz', () {
      expect(ProfileValidators.fullName(''), isNotNull);
      expect(ProfileValidators.fullName('   '), isNotNull);
      expect(ProfileValidators.fullName(null), isNotNull);
      expect(ProfileValidators.fullName('Deniz'), isNull);
    });

    test('e-posta biçimi', () {
      for (final valid in [
        'deniz@example.com',
        'deniz.kaya+gida@mail.com.tr',
        '  deniz@example.com ',
      ]) {
        expect(ProfileValidators.email(valid), isNull, reason: valid);
      }
      for (final invalid in [
        '',
        'deniz',
        'deniz@',
        'deniz@example',
        'deniz@example.c',
        'de niz@example.com',
        '@example.com',
      ]) {
        expect(ProfileValidators.email(invalid), isNotNull, reason: invalid);
      }
    });

    test('Türkiye cep telefonu biçimleri normalize edilir', () {
      const expected = '+90 532 123 45 67';
      for (final input in [
        '05321234567',
        '5321234567',
        '+905321234567',
        '+90 532 123 45 67',
        '0 (532) 123-45-67',
        '905321234567',
      ]) {
        expect(
          ProfileValidators.normalizePhone(input),
          expected,
          reason: input,
        );
        expect(ProfileValidators.phone(input), isNull, reason: input);
      }
    });

    test('geçersiz telefonlar', () {
      for (final input in [
        '',
        '0532123456', // eksik hane
        '053212345678', // fazla hane
        '02161234567', // sabit hat
        '+44 7911 123456', // yabancı
        '0532 123 45 6a',
      ]) {
        expect(ProfileValidators.phone(input), isNotNull, reason: input);
      }
    });
  });
}
