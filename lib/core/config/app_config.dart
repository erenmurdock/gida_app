import 'package:flutter/foundation.dart';

/// Veri kaynağı: debug/profile'da varsayılan `mock`; release'de her zaman
/// `supabase`.
enum DataSource { mock, supabase }

/// Yapılandırmada bulunan bir sorun. Yalnızca değişken ADI taşır, değer değil.
enum ConfigIssue {
  mockInRelease(
    'DATA_SOURCE',
    'Yayın derlemesinde mock veri kaynağı kullanılamaz.',
  ),
  invalidDataSource('DATA_SOURCE', 'DATA_SOURCE değeri geçersiz.'),
  missingSupabaseUrl('SUPABASE_URL', 'Eksik.'),
  missingSupabaseKey('SUPABASE_PUBLISHABLE_KEY', 'Eksik.'),
  missingStadiaKey('STADIA_API_KEY', 'Eksik.');

  const ConfigIssue(this.variable, this.message);
  final String variable;
  final String message;
}

/// [resolveAppConfig] sonucu: [issues] boşsa yapılandırma geçerlidir.
class ResolvedConfig {
  const ResolvedConfig({required this.dataSource, this.issues = const []});

  final DataSource dataSource;
  final List<ConfigIssue> issues;

  bool get isValid => issues.isEmpty;
}

/// Saf yapılandırma kuralları (test edilebilir).
///
/// - Release: veri kaynağı yalnızca `supabase` (boş = supabase; `mock` ve
///   bilinmeyen değerler reddedilir); Supabase adresi, anahtarı ve Stadia
///   anahtarı zorunlu.
/// - Debug/profile: eski davranış (`supabase` değilse mock; hiçbir şey zorunlu
///   değil).
ResolvedConfig resolveAppConfig({
  required bool isRelease,
  required Map<String, String> env,
}) {
  final raw = (env['DATA_SOURCE'] ?? '').trim();
  if (!isRelease) {
    return ResolvedConfig(
      dataSource: raw == 'supabase' ? DataSource.supabase : DataSource.mock,
    );
  }
  final issues = <ConfigIssue>[];
  if (raw == 'mock') {
    issues.add(ConfigIssue.mockInRelease);
  } else if (raw.isNotEmpty && raw != 'supabase') {
    issues.add(ConfigIssue.invalidDataSource);
  }
  bool blank(String key) => (env[key] ?? '').trim().isEmpty;
  if (blank('SUPABASE_URL')) issues.add(ConfigIssue.missingSupabaseUrl);
  if (blank('SUPABASE_PUBLISHABLE_KEY')) {
    issues.add(ConfigIssue.missingSupabaseKey);
  }
  if (blank('STADIA_API_KEY')) issues.add(ConfigIssue.missingStadiaKey);
  return ResolvedConfig(dataSource: DataSource.supabase, issues: issues);
}

/// Derleme zamanı yapılandırması (`--dart-define-from-file=env/dev.json`).
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Stadia Maps harita anahtarı; debug'da boşsa harita karoları yüklenmez,
  /// release'de boşsa uygulama açılmaz (yapılandırma hatası ekranı).
  static const stadiaApiKey = String.fromEnvironment('STADIA_API_KEY');
  static const _dataSourceRaw = String.fromEnvironment('DATA_SOURCE');

  static final ResolvedConfig resolved = resolveAppConfig(
    isRelease: kReleaseMode,
    env: const {
      'DATA_SOURCE': _dataSourceRaw,
      'SUPABASE_URL': supabaseUrl,
      'SUPABASE_PUBLISHABLE_KEY': supabasePublishableKey,
      'STADIA_API_KEY': stadiaApiKey,
    },
  );

  static DataSource get dataSource => resolved.dataSource;
}
