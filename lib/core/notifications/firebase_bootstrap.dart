import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../config/app_config.dart';
import '../crash/crash_reporter.dart';
import '../crash/crash_reporting.dart';
import '../crash/firebase_crash_reporter.dart';

/// Firebase'i yalnızca Android'de ve Supabase modunda başlatır. iOS henüz
/// yapılandırılmadı (`DefaultFirebaseOptions` fırlatır), mock modda push yok.
/// Başlatma hata verirse uygulama yine açılır; push katmanı no-op kalır.
/// Başarıyı döndürür.
Future<bool> initFirebaseIfNeeded() async {
  if (AppConfig.dataSource != DataSource.supabase) return false;
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    return true;
  } on Object catch (error) {
    debugPrint('Firebase başlatılamadı, push kapalı: $error');
    return false;
  }
}

/// Crashlytics'i yalnızca Firebase hazırsa kurar (Android + Supabase modu).
/// Toplama yalnızca release'de (ya da debug'da `CRASH_TEST=true` ile) açılır;
/// native taraf manifest'te varsayılan KAPALI başlar. Firebase yoksa no-op
/// döner. Global hata yakalayıcılar da burada kurulur.
Future<CrashReporter> initCrashReportingIfReady({
  required bool firebaseReady,
}) async {
  if (!firebaseReady) return const NoopCrashReporter();
  try {
    final reporter = FirebaseCrashReporter();
    await reporter.setCollectionEnabled(kReleaseMode || crashTestEnabled);
    CrashReporting.instance = reporter;
    installCrashHandlers(reporter);
    if (crashTestEnabled) {
      // Gizli deneme yolu: tek seferlik ölümcül olmayan test hatası.
      await reporter.recordError(
        Exception('Crashlytics deneme hatası'),
        StackTrace.current,
        fatal: false,
        reason: 'CRASH_TEST',
      );
    }
    return reporter;
  } on Object catch (error) {
    debugPrint('Crashlytics başlatılamadı: $error');
    return const NoopCrashReporter();
  }
}
