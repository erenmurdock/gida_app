/// Veri kaynağı: varsayılan `mock`; `supabase` gerçek backend'i kullanır.
enum DataSource { mock, supabase }

/// Derleme zamanı yapılandırması (`--dart-define-from-file=env/dev.json`).
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Stadia Maps harita anahtarı; boşsa harita karoları yüklenmez.
  static const stadiaApiKey = String.fromEnvironment('STADIA_API_KEY');
  static const _dataSourceRaw = String.fromEnvironment(
    'DATA_SOURCE',
    defaultValue: 'mock',
  );

  static DataSource get dataSource =>
      _dataSourceRaw == 'supabase' ? DataSource.supabase : DataSource.mock;
}
