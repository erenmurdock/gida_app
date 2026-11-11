import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// `DATA_SOURCE=supabase` ise Supabase'i başlatır; mock modunda hiçbir şey yapmaz.
Future<void> initSupabaseIfNeeded() async {
  if (AppConfig.dataSource != DataSource.supabase) return;
  if (AppConfig.supabaseUrl.isEmpty ||
      AppConfig.supabasePublishableKey.isEmpty) {
    throw StateError(
      'Supabase yapılandırması eksik: SUPABASE_URL ve '
      'SUPABASE_PUBLISHABLE_KEY değerlerini env/dev.json içinde ver ve '
      'uygulamayı --dart-define-from-file=env/dev.json ile çalıştır.',
    );
  }
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );
}
