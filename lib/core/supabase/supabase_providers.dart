import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Etkin veri kaynağı (testlerde ezilebilir).
final dataSourceProvider = Provider<DataSource>((ref) => AppConfig.dataSource);

/// Supabase istemcisi. Mock modunda okunursa hata verir.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  if (ref.watch(dataSourceProvider) != DataSource.supabase) {
    throw StateError(
      'Supabase istemcisi yalnızca DATA_SOURCE=supabase iken kullanılabilir.',
    );
  }
  return Supabase.instance.client;
});
