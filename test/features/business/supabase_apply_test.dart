import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/utils/geo.dart';
import 'package:gida_app/features/bag/domain/bag_category.dart';
import 'package:gida_app/features/business/data/business_error_mapper.dart';
import 'package:gida_app/features/business/data/supabase_business_repository.dart';
import 'package:gida_app/features/business/domain/application_exception.dart';
import 'package:gida_app/features/business/domain/business.dart';
import 'package:gida_app/features/business/domain/business_application.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _biz = '00000000-0000-4000-8000-0000000000b1';

/// Atılan istekleri kaydeden sahte HTTP; ağ yok.
class _Http {
  _Http(this.handler);

  final http.Response Function(http.Request request) handler;
  final requests = <http.Request>[];

  SupabaseClient get client => SupabaseClient(
    'http://localhost',
    'anon',
    httpClient: MockClient((request) async {
      requests.add(request);
      final r = handler(request);
      return http.Response.bytes(
        r.bodyBytes,
        r.statusCode,
        request: request,
        headers: r.headers,
      );
    }),
  );

  Map<String, dynamic> bodyOf(int i) =>
      jsonDecode(requests[i].body) as Map<String, dynamic>;
}

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// `detail` PostgREST'te JSON metni olarak gelir.
http.Response _error(String code, [Map<String, Object?>? detail]) => _json({
  'code': code,
  'message': 'hata',
  'details': detail == null ? null : jsonEncode(detail),
  'hint': null,
}, 400);

const _application = BusinessApplication(
  name: 'Yeni Fırın',
  category: BagCategory.pastane,
  address: 'Bahariye Caddesi 10, Kadıköy',
  location: GeoPoint(40.987, 29.026),
  ownerName: 'Deniz Kaya',
  taxNumber: '1234567890',
  iban: 'TR330006100519786457841326',
);

Map<String, dynamic> _myBusinessRow() => {
  'id': _biz,
  'ad': 'Yeni Fırın',
  'adres': 'Bahariye Caddesi 10, Kadıköy',
  'kategori': 'pastane',
  'durum': 'beklemede',
  'lat': 40.987,
  'lng': 29.026,
  'rol': 'sahip',
  'puan': 0,
  'degerlendirme_sayisi': 0,
  'olusturma_zamani': '2026-11-13T09:00:00+00:00',
  'commission_rate': 0.15,
  'free_until': null,
  'onay_zamani': null,
  'yetkili_ad': 'Deniz Kaya',
  'vergi_no': '1234567890',
  'iban': 'TR330006100519786457841326',
};

void main() {
  test('apply: apply_business parametreleri; sonra işletme okunur', () async {
    final fake = _Http((request) {
      if (request.url.path.endsWith('/rpc/apply_business')) {
        return _json(_biz);
      }
      return _json([_myBusinessRow()]); // my_businesses
    });
    final repo = SupabaseBusinessRepository(fake.client);

    final business = await repo.apply('yok-sayilir', _application);

    expect(fake.requests.first.url.path, endsWith('/rpc/apply_business'));
    expect(fake.bodyOf(0), {
      'p_ad': 'Yeni Fırın',
      'p_kategori': 'pastane',
      'p_adres': 'Bahariye Caddesi 10, Kadıköy',
      'p_lat': 40.987,
      'p_lng': 29.026,
      'p_yetkili_ad': 'Deniz Kaya',
      'p_vergi_no': '1234567890',
      'p_iban': 'TR330006100519786457841326',
    });
    expect(fake.requests[1].url.path, endsWith('/rpc/my_businesses'));
    expect(fake.bodyOf(1), {'p_business_id': _biz});
    expect(business.id, _biz);
    expect(business.status, BusinessStatus.beklemede);
  });

  group('GB005: alan hatası', () {
    const expected = {
      'ad': ApplicationField.name,
      'kategori': ApplicationField.category,
      'adres': ApplicationField.address,
      'konum': ApplicationField.location,
      'yetkili_ad': ApplicationField.ownerName,
      'vergi_no': ApplicationField.taxNumber,
      'iban': ApplicationField.iban,
    };

    for (final entry in expected.entries) {
      test('${entry.key} → ${entry.value.name}', () async {
        final fake = _Http((_) => _error('GB005', {'alan': entry.key}));
        final repo = SupabaseBusinessRepository(fake.client);
        await expectLater(
          repo.apply('u', _application),
          throwsA(
            isA<ApplicationFieldException>()
                .having((e) => e.field, 'field', entry.value)
                .having((e) => e.message, 'message', isNotEmpty),
          ),
        );
        expect(fake.requests, hasLength(1)); // başarısızda okuma yok
      });
    }

    test('alanlar doğru adıma bağlı (1. adım işletme, 2. adım ödeme)', () {
      expect(ApplicationField.name.step, 0);
      expect(ApplicationField.category.step, 0);
      expect(ApplicationField.address.step, 0);
      expect(ApplicationField.location.step, 0);
      expect(ApplicationField.ownerName.step, 1);
      expect(ApplicationField.taxNumber.step, 1);
      expect(ApplicationField.iban.step, 1);
    });

    test('detail çözülmüş harita olarak da okunur', () {
      const e = PostgrestException(
        message: 'hata',
        code: 'GB005',
        details: {'alan': 'iban'},
      );
      expect(
        applicationExceptionFromPostgrest(e),
        isA<ApplicationFieldException>().having(
          (e) => e.field,
          'field',
          ApplicationField.iban,
        ),
      );
    });

    test('bilinmeyen alan / bozuk ya da eksik detail eşlenmez', () {
      for (final details in <Object?>[
        '{"alan":"telefon"}',
        '{"baska":"iban"}',
        'json değil',
        null,
      ]) {
        final e = PostgrestException(
          message: 'hata',
          code: 'GB005',
          details: details,
        );
        expect(
          applicationExceptionFromPostgrest(e),
          isNull,
          reason: '$details',
        );
      }
    });
  });

  group('GB006: başvuru sınırı', () {
    test('bekleyen', () async {
      final fake = _Http((_) => _error('GB006', {'neden': 'bekleyen'}));
      final repo = SupabaseBusinessRepository(fake.client);
      final error = await repo
          .apply('u', _application)
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(error, isA<ApplicationPendingException>());
      expect(
        (error! as ApplicationException).message,
        'İnceleme bekleyen bir başvurun zaten var. Sonuçlanınca yeni '
        'başvuru yapabilirsin.',
      );
    });

    test('sinir', () async {
      final fake = _Http((_) => _error('GB006', {'neden': 'sinir'}));
      final repo = SupabaseBusinessRepository(fake.client);
      final error = await repo
          .apply('u', _application)
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(error, isA<ApplicationRateLimitException>());
      expect(
        (error! as ApplicationException).message,
        contains('24 saatte en fazla 3 başvuru'),
      );
    });

    test('iki neden farklı mesaj verir', () {
      expect(
        const ApplicationPendingException().message,
        isNot(const ApplicationRateLimitException().message),
      );
    });

    test('bilinmeyen neden eşlenmez', () {
      const e = PostgrestException(
        message: 'hata',
        code: 'GB006',
        details: '{"neden":"yeni"}',
      );
      expect(applicationExceptionFromPostgrest(e), isNull);
    });
  });

  test('diğer hatalar (GB001, 22023) olduğu gibi yükselir', () async {
    for (final code in ['GB001', '22023']) {
      final fake = _Http((_) => _error(code));
      final repo = SupabaseBusinessRepository(fake.client);
      await expectLater(
        repo.apply('u', _application),
        throwsA(isA<PostgrestException>().having((e) => e.code, 'code', code)),
      );
    }
  });
}
