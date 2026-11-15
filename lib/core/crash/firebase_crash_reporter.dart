import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'crash_reporter.dart';

/// Firebase Crashlytics sarmalayıcısı. Raporlama uygulamayı ASLA çökertmez:
/// her çağrının hatası yutulur.
class FirebaseCrashReporter implements CrashReporter {
  FirebaseCrashReporter([FirebaseCrashlytics? crashlytics])
    : _crashlytics = crashlytics ?? FirebaseCrashlytics.instance;

  final FirebaseCrashlytics _crashlytics;
  bool _active = false;

  @override
  bool get isActive => _active;

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      debugPrint('Crashlytics çağrısı başarısız: $error');
    }
  }

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    _active = enabled;
    await _safe(() => _crashlytics.setCrashlyticsCollectionEnabled(enabled));
  }

  @override
  Future<void> setUserId(String userId) =>
      _safe(() => _crashlytics.setUserIdentifier(userId));

  // Crashlytics'te tanımlayıcı boş metinle temizlenir.
  @override
  Future<void> clearUserId() => _safe(() => _crashlytics.setUserIdentifier(''));

  @override
  Future<void> setKey(String key, String value) =>
      _safe(() => _crashlytics.setCustomKey(key, value));

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
    String? reason,
  }) => _safe(
    () => _crashlytics.recordError(error, stack, fatal: fatal, reason: reason),
  );

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) =>
      _safe(() => _crashlytics.recordFlutterError(details));
}
