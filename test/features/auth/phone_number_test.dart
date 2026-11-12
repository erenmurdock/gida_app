import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/phone_number.dart';
import 'package:gida_app/features/auth/data/supabase_auth_repository.dart';
import 'package:gida_app/features/auth/domain/auth_failure.dart';
import 'package:gida_app/features/auth/presentation/widgets/phone_input_formatter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('PhoneNumber', () {
    test('nationalDigits: yaygın biçimleri 10 haneye indirir', () {
      for (final input in [
        '5321234567',
        '0532 123 45 67',
        '+90 532 123 45 67',
        '905321234567',
        '+905321234567',
      ]) {
        expect(PhoneNumber.nationalDigits(input), '5321234567', reason: input);
      }
    });

    test('isValidNational: 5 ile başlayan 10 hane', () {
      expect(PhoneNumber.isValidNational('5321234567'), isTrue);
      expect(PhoneNumber.isValidNational('4321234567'), isFalse);
      expect(PhoneNumber.isValidNational('532123456'), isFalse);
    });

    test('toE164 ve display', () {
      expect(PhoneNumber.toE164('5321234567'), '+905321234567');
      // Supabase '+' olmadan saklar.
      expect(PhoneNumber.display('905321234567'), '+90 532 123 45 67');
      expect(PhoneNumber.display('+905321234567'), '+90 532 123 45 67');
      expect(PhoneNumber.display(''), '');
    });
  });

  group('PhoneInputFormatter', () {
    TextEditingValue type(String text) => const PhoneInputFormatter()
        .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text));

    test('boşluklu 5XX XXX XX XX, en fazla 10 hane', () {
      expect(type('5321234567').text, '532 123 45 67');
      expect(type('53212').text, '532 12');
      expect(type('53212345678999').text, '532 123 45 67');
    });

    test('baştaki 0 ve +90 atılır, harfler yok sayılır', () {
      expect(type('0532 123 45 67').text, '532 123 45 67');
      expect(type('+90 532 123 45 67').text, '532 123 45 67');
      expect(type('5a3b2').text, '532');
    });
  });

  group('mapAuthError', () {
    test('süresi geçmiş / yanlış kod', () {
      final failure = mapAuthError(
        const AuthApiException(
          'Token has expired or is invalid',
          statusCode: '403',
          code: 'otp_expired',
        ),
      );
      expect(failure.kind, AuthFailureKind.expiredCode);
    });

    test('çok fazla deneme', () {
      expect(
        mapAuthError(
          const AuthApiException(
            'rate limit',
            statusCode: '429',
            code: 'over_sms_send_rate_limit',
          ),
        ).kind,
        AuthFailureKind.tooManyRequests,
      );
    });

    test('ağ hatası', () {
      expect(
        mapAuthError(AuthRetryableFetchException()).kind,
        AuthFailureKind.network,
      );
    });

    test('geçersiz telefon ve bilinmeyen hata', () {
      expect(
        mapAuthError(
          const AuthApiException(
            'invalid',
            statusCode: '422',
            code: 'validation_failed',
          ),
        ).kind,
        AuthFailureKind.invalidPhone,
      );
      expect(mapAuthError(StateError('x')).kind, AuthFailureKind.unknown);
    });

    test('her tür için Türkçe mesaj var', () {
      for (final kind in AuthFailureKind.values) {
        expect(AuthFailure(kind).message, isNotEmpty);
      }
    });
  });
}
