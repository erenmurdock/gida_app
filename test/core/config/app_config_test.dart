import 'package:flutter_test/flutter_test.dart';
import 'package:gida_app/core/config/app_config.dart';

const _full = {
  'DATA_SOURCE': 'supabase',
  'SUPABASE_URL': 'https://x.supabase.co',
  'SUPABASE_PUBLISHABLE_KEY': 'k',
  'STADIA_API_KEY': 's',
};

void main() {
  group('release', () {
    test('tam yapılandırma geçerli, kaynak supabase', () {
      final r = resolveAppConfig(isRelease: true, env: _full);
      expect(r.isValid, isTrue);
      expect(r.dataSource, DataSource.supabase);
    });

    test('DATA_SOURCE boşsa supabase', () {
      final r = resolveAppConfig(
        isRelease: true,
        env: {..._full, 'DATA_SOURCE': ''},
      );
      expect(r.isValid, isTrue);
      expect(r.dataSource, DataSource.supabase);
    });

    test('mock reddedilir', () {
      final r = resolveAppConfig(
        isRelease: true,
        env: {..._full, 'DATA_SOURCE': 'mock'},
      );
      expect(r.issues, [ConfigIssue.mockInRelease]);
      expect(r.dataSource, DataSource.supabase);
    });

    test('bilinmeyen değer reddedilir', () {
      final r = resolveAppConfig(
        isRelease: true,
        env: {..._full, 'DATA_SOURCE': 'foo'},
      );
      expect(r.issues, [ConfigIssue.invalidDataSource]);
    });

    test('eksik anahtarlar tek tek raporlanır', () {
      final r = resolveAppConfig(isRelease: true, env: const {});
      expect(r.issues, [
        ConfigIssue.missingSupabaseUrl,
        ConfigIssue.missingSupabaseKey,
        ConfigIssue.missingStadiaKey,
      ]);
    });

    test('yalnızca boşluk olan değer eksik sayılır', () {
      final r = resolveAppConfig(
        isRelease: true,
        env: {..._full, 'STADIA_API_KEY': '  '},
      );
      expect(r.issues, [ConfigIssue.missingStadiaKey]);
    });

    test('sorun metinleri değer içermez', () {
      final r = resolveAppConfig(
        isRelease: true,
        env: {..._full, 'DATA_SOURCE': 'mock'},
      );
      for (final i in r.issues) {
        expect('${i.variable}${i.message}', isNot(contains('supabase.co')));
      }
    });
  });

  group('debug/profile', () {
    test('varsayılan mock, hiçbir şey zorunlu değil', () {
      final r = resolveAppConfig(isRelease: false, env: const {});
      expect(r.isValid, isTrue);
      expect(r.dataSource, DataSource.mock);
    });

    test('supabase seçilebilir; diğer değerler mock', () {
      expect(
        resolveAppConfig(isRelease: false, env: _full).dataSource,
        DataSource.supabase,
      );
      expect(
        resolveAppConfig(
          isRelease: false,
          env: {'DATA_SOURCE': 'foo'},
        ).dataSource,
        DataSource.mock,
      );
    });
  });
}
