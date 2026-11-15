import 'package:flutter/foundation.dart';

/// Hata raporlama soyutlaması (Crashlytics). Mock mod, iOS, debug ve testlerde
/// [NoopCrashReporter] kullanılır. KVKK: buraya yalnızca Supabase kullanıcı
/// uuid'i, uygulama modu ve ekran şablonu verilir; başka kişisel veri ASLA.
abstract class CrashReporter {
  /// Toplama gerçekten açık mı (yalnızca Firebase hazırsa ve release/deneme).
  bool get isActive;

  Future<void> setCollectionEnabled(bool enabled);

  /// Yalnızca Supabase kullanıcı uuid'i.
  Future<void> setUserId(String userId);

  /// Çıkışta/hesap silmede tanımlayıcıyı temizler.
  Future<void> clearUserId();

  Future<void> setKey(String key, String value);

  /// [fatal] false: ölümcül olmayan kayıt.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
    String? reason,
  });

  /// Framework hatası (`FlutterError.onError`); ölümcül DEĞİL.
  Future<void> recordFlutterError(FlutterErrorDetails details);
}

class NoopCrashReporter implements CrashReporter {
  const NoopCrashReporter();

  @override
  bool get isActive => false;

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> setUserId(String userId) async {}

  @override
  Future<void> clearUserId() async {}

  @override
  Future<void> setKey(String key, String value) async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
    String? reason,
  }) async {}

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async {}
}
