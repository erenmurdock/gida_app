import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../config/app_config.dart';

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
