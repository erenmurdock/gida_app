/// Cihazın push altyapısı (FCM + yerel bildirim). Mock modda, iOS'ta ve
/// testlerde [NoopPushService]; Android + Supabase modunda `FirebasePushService`.
///
/// Çağıranlar hataları yutar: push hiçbir akışı bozmamalıdır.
abstract interface class PushService {
  /// Gerçek push altyapısı var mı (no-op'ta false: izin sorulmaz, token
  /// kaydedilmez).
  bool get isAvailable;

  /// Kanalları kurar ve ön plan mesajlarını dinlemeye başlar. İdempotent.
  Future<void> initialize();

  /// Bildirim izni verilmiş mi (Android 13 altında her zaman evet).
  Future<bool> isPermissionGranted();

  /// Sistem iznini ister; verildiyse true.
  Future<bool> requestPermission();

  Future<String?> getToken();

  Future<void> deleteToken();

  Stream<String> get onTokenRefresh;

  /// Ön planda gelen son bildirimin data'sı (B3b'de dokunma yönlendirmesi).
  Map<String, String>? get lastForegroundData;
}

class NoopPushService implements PushService {
  const NoopPushService();

  @override
  bool get isAvailable => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> isPermissionGranted() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Map<String, String>? get lastForegroundData => null;
}
