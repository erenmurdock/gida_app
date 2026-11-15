import 'package:flutter/foundation.dart';

import 'crash_reporter.dart';
import 'expected_errors.dart';

/// Gizli deneme yolu: `--dart-define=CRASH_TEST=true`. `const` + `!kReleaseMode`
/// olduğundan release derlemesinde ağaç budanır, bu yol derlemeye girmez.
const bool crashTestEnabled =
    bool.fromEnvironment('CRASH_TEST') && !kReleaseMode;

/// Süreç genelindeki raporlayıcı. `main` Firebase hazırsa ayarlar; aksi halde
/// (mock, iOS, debug, test) no-op kalır.
abstract final class CrashReporting {
  static CrashReporter instance = const NoopCrashReporter();
}

/// Beklenmeyen hatayı raporlar; kullanıcıya mesajla gösterilen beklenen
/// hatalar (ağ, GA/GB/GC kodları, oturum yok vb.) [isExpectedError] ile elenir.
/// Raporlama hiçbir zaman fırlatmaz. [reason] sabit bir metin olmalı (kişisel
/// veri yok).
void reportUnexpected(Object error, [StackTrace? stack, String? reason]) {
  if (isExpectedError(error)) return;
  try {
    CrashReporting.instance.recordError(
      error,
      stack,
      fatal: false,
      reason: reason,
    );
  } on Object {
    // Raporlama uygulamayı etkilemez.
  }
}

/// Global handler'ları kurar; beklenen hatalar elenir.
/// - `FlutterError.onError`: framework hatası, ölümcül DEĞİL.
/// - `PlatformDispatcher.onError`: yakalanmamış asenkron hata, ölümcül.
void installCrashHandlers(CrashReporter reporter) {
  final previousFlutterOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!isExpectedError(details.exception)) {
      reporter.recordFlutterError(details);
    }
    if (previousFlutterOnError != null) {
      previousFlutterOnError(details);
    } else {
      FlutterError.presentError(details);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (!isExpectedError(error)) {
      reporter.recordError(error, stack, fatal: true);
    }
    debugPrint('Yakalanmamış hata: $error');
    return true;
  };
}
