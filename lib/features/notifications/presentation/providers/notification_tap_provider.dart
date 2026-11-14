import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../business/presentation/providers/app_mode_providers.dart';
import '../../../profile/presentation/providers/user_providers.dart';
import '../../domain/notification_route.dart';
import 'notification_providers.dart';

/// Dokunulmuş ama henüz uygulanmamış bildirim rotası (beyaz listeden
/// geçmiş). Oturum/profil hazır olana kadar bekler.
final pendingNotificationRouteProvider =
    NotifierProvider<PendingNotificationRoute, String?>(
      PendingNotificationRoute.new,
    );

class PendingNotificationRoute extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String route) => state = route;

  void clear() => state = null;
}

/// Aynı rotaya bu süre içinde gelen ikinci dokunma yok sayılır (aynı
/// bildirimin iki yoldan bildirilmesine karşı).
const notificationTapDedupeWindow = Duration(seconds: 2);

/// Bildirime dokunmayı ekrana çevirir (`GidaApp` izler). Üç yol: uygulama
/// kapalıyken (`getInitialTapData`), arka planda ve ön plandaki yerel
/// bildirim (`onNotificationTap`). Yalnızca beyaz listedeki rotalar
/// (`/bag/<uuid>`, `/order/<uuid>`) uygulanır. Oturum yoksa ya da profil
/// yükleniyorsa rota bekletilir (router redirect'iyle çakışmaz). İşletme
/// modundaysa önce müşteri moduna geçilir. Push yoksa no-op.
final notificationTapProvider = Provider<void>((ref) {
  final push = ref.watch(pushServiceProvider);
  if (!push.isAvailable) return;

  String? lastRoute;
  DateTime? lastAt;

  bool ready() {
    if (ref.read(authUserProvider) == null) return false;
    if (!ref.read(isSupabaseModeProvider)) return true;
    final profile = ref.read(currentUserProvider);
    if (profile.hasValue) {
      return (profile.value?.fullName ?? '').trim().isNotEmpty;
    }
    // Okunurken bekle; hata olursa router da geçirir.
    return !profile.isLoading;
  }

  void tryApply() {
    final route = ref.read(pendingNotificationRouteProvider);
    if (route == null || !ready()) return;
    ref.read(pendingNotificationRouteProvider.notifier).clear();
    if (ref.read(appModeProvider).isBusiness) {
      ref.read(appModeProvider.notifier).switchToCustomer();
    }
    unawaited(ref.read(appRouterProvider).push<void>(route));
  }

  void enqueue(Map<String, String>? data) {
    final route = routeFromData(data);
    if (route == null) return;
    final now = ref.read(clockProvider)();
    final previous = lastAt;
    if (route == lastRoute &&
        previous != null &&
        now.difference(previous) < notificationTapDedupeWindow) {
      return;
    }
    lastRoute = route;
    lastAt = now;
    ref.read(pendingNotificationRouteProvider.notifier).set(route);
  }

  final subscription = push.onNotificationTap.listen(enqueue, onError: (_) {});
  ref.onDispose(subscription.cancel);

  ref
    ..listen(pendingNotificationRouteProvider, (_, _) => tryApply())
    ..listen(authUserProvider, (_, user) {
      if (user == null) {
        // Çıkışta bekleyen rota başka kullanıcıya sızmasın.
        ref.read(pendingNotificationRouteProvider.notifier).clear();
        lastRoute = null;
        lastAt = null;
      } else {
        tryApply();
      }
    })
    ..listen(currentUserProvider, (_, _) => tryApply());

  // Kapalıyken dokunulan bildirim: süreç başına bir kez.
  unawaited(() async {
    try {
      await push.initialize();
      enqueue(await push.getInitialTapData());
    } on Object catch (error) {
      debugPrint('Bildirim dokunması okunamadı: $error');
    }
  }());
});
