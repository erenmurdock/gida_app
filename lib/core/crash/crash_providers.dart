import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/signed_in_user.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/business/presentation/providers/app_mode_providers.dart';
import '../router/app_router.dart';
import 'crash_reporter.dart';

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
