import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_config.dart';
import 'core/config/config_error_screen.dart';
import 'core/notifications/firebase_bootstrap.dart';
import 'core/crash/crash_providers.dart';
import 'core/router/app_router.dart';
import 'core/supabase/supabase_bootstrap.dart';
import 'core/theme/app_theme.dart';
import 'features/favorites/presentation/providers/favorites_providers.dart';
import 'features/notifications/presentation/providers/notification_providers.dart';
import 'features/notifications/presentation/providers/notification_tap_provider.dart';
import 'features/notifications/presentation/providers/push_sync_provider.dart';
import 'features/profile/data/location_preference_store.dart';
import 'features/profile/presentation/providers/location_preference_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  _registerFontLicense();
  final issues = AppConfig.resolved.issues;
  if (issues.isNotEmpty) {
    // Yayın derlemesinde yapılandırma eksik/yanlış: uygulama açılmaz.
    runApp(ConfigErrorApp(issues: issues));
    return;
  }
  await initSupabaseIfNeeded();
  final firebaseReady = await initFirebaseIfNeeded();
  final crashReporter = await initCrashReportingIfReady(
    firebaseReady: firebaseReady,
  );
  // Konum tercihi (her modda) ve push izin bayrağı için; okunamazsa tercih
  // yalnızca bellekte tutulur.
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } on Object {
    prefs = null;
  }
  runApp(
    ProviderScope(
      overrides: [
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        crashReporterProvider.overrideWithValue(crashReporter),
        if (prefs != null) ...[
          sharedPreferencesProvider.overrideWithValue(prefs),
          locationPreferenceStoreProvider.overrideWithValue(
            LocationPreferenceStore(prefs),
          ),
        ],
      ],
      child: const GidaApp(),
    ),
  );
}

/// Gömülü Nunito'nun OFL lisansı, Flutter lisans sayfasında görünsün diye.
void _registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Nunito'], license);
  });
}

class GidaApp extends ConsumerWidget {
  const GidaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    // Favoriler açılışta paketlerle birlikte yüklensin; kalpler boş başlamasın.
    ref.listen(favoritesProvider, (_, _) {});
    // "Mevcut konumum" seçiliyse konum izni açılışta istenir; verilmezse
    // Moda kullanılır. Semt seçiliyse izin istenmez.
    ref.listen(activeLocationProvider, (_, _) {});
    // Girişte ve her açılışta push token'ı senkronlanır (no-op olabilir).
    ref.watch(pushSyncProvider);
    // Bildirime dokununca ilgili ekran (no-op olabilir).
    ref.watch(notificationTapProvider);
    // Crashlytics bağlamı: yalnızca uuid, mod, ekran şablonu (no-op olabilir).
    ref.watch(crashIdentityProvider);
    // CRASH_TEST: deneme hatası kimlik yazıldıktan sonra (yalnızca debug).
    ref.watch(crashTestProvider);
    return MaterialApp.router(
      title: 'Gıda App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
