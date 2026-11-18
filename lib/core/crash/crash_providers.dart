import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/signed_in_user.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/business/presentation/providers/app_mode_providers.dart';
import '../router/app_router.dart';
import 'crash_reporter.dart';
import 'crash_reporting.dart';

/// `main` Firebase hazırsa Crashlytics'li raporlayıcıyla ezer; varsayılan
/// no-op (mock mod, iOS, debug, testler).
final crashReporterProvider = Provider<CrashReporter>(
  (ref) => const NoopCrashReporter(),
);

/// Crashlytics bağlamı (KVKK): YALNIZCA Supabase kullanıcı uuid'i, uygulama
/// modu (`musteri`/`isletme`) ve ekran şablonu (`/bag/:id`, parametresiz).
/// Telefon, ad, e-posta, konum, teslim kodu, token ASLA. Oturum kapanınca
/// (çıkış, hesap silme, oturum bitişi) tanımlayıcı temizlenir. `GidaApp` izler.
final crashIdentityProvider = Provider<void>((ref) {
  final reporter = ref.watch(crashReporterProvider);

  void applyUser(SignedInUser? user) {
    if (user == null) {
      reporter.clearUserId();
    } else {
      reporter.setUserId(user.id);
    }
  }

  void applyMode(AppMode mode) =>
      reporter.setKey('app_mode', mode.isBusiness ? 'isletme' : 'musteri');

  applyUser(ref.read(authUserProvider));
  applyMode(ref.read(appModeProvider));
  ref
    ..listen(authUserProvider, (_, user) => applyUser(user))
    ..listen(appModeProvider, (_, mode) => applyMode(mode));

  final router = ref.watch(appRouterProvider);
  String? lastScreen;
  void applyScreen() {
    try {
      final path = router.routerDelegate.currentConfiguration.fullPath;
      if (path.isEmpty || path == lastScreen) return;
      lastScreen = path;
      reporter.setKey('screen', path);
    } on Object {
      // Henüz yönlendirme yok; sonraki değişimde denenir.
    }
  }

  applyScreen();
  router.routerDelegate.addListener(applyScreen);
  ref.onDispose(() => router.routerDelegate.removeListener(applyScreen));
});

/// Deneme hatasının gönderilip gönderilmeyeceği; testte ezilir. Release'de
/// `crashTestEnabled` zaten `false` (const).
final crashTestEnabledProvider = Provider<bool>((ref) => crashTestEnabled);

/// `CRASH_TEST` deneme hatası: kimlik/anahtarlar yazıldıktan SONRA, tek sefer.
/// Koşullar: ilk kare çizildi, oturum açık, router giriş/yükleniyor
/// ekranında değil. Crashlytics özel anahtarları rapor anındaki değerle
/// ekler; bu yüzden açılışta (kimlikten önce) gönderilirse anahtarsız çıkar.
final crashTestProvider = Provider<void>((ref) {
  if (!ref.watch(crashTestEnabledProvider)) return;
  ref.watch(crashIdentityProvider);
  final reporter = ref.watch(crashReporterProvider);
  final router = ref.watch(appRouterProvider);

  var firstFrameDone = false;
  var sent = false;
  var disposed = false;

  void trySend() {
    if (sent || disposed || !firstFrameDone) return;
    if (ref.read(authUserProvider) == null) return;
    try {
      final path = router.routerDelegate.currentConfiguration.fullPath;
      if (path.isEmpty ||
          path == AppRoutes.authLoading ||
          path.startsWith(AppRoutes.login)) {
        return;
      }
    } on Object {
      return;
    }
    sent = true;
    reporter.recordError(
      Exception('Crashlytics deneme hatası'),
      StackTrace.current,
      fatal: false,
      reason: 'CRASH_TEST',
    );
  }

  ref.listen(authUserProvider, (_, _) => trySend());
  router.routerDelegate.addListener(trySend);
  ref.onDispose(() {
    disposed = true;
    router.routerDelegate.removeListener(trySend);
  });
  WidgetsBinding.instance.addPostFrameCallback((_) {
    firstFrameDone = true;
    // Anahtarlar (async) kuyruğa girsin; gönderim bir sonraki turda.
    Future<void>.delayed(const Duration(milliseconds: 500), trySend);
  });
});
