import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'notification_providers.dart';

/// Sistem bildirim izninin kullanıcıya gösterilen durumu.
enum NotificationPermissionStatus {
  /// Push altyapısı yok (mock, iOS, test): kart gösterilmez.
  unavailable,
  granted,

  /// İzin yok ve cihazda hiç sorulmadı: "Bildirimleri aç".
  notAsked,

  /// İzin yok ve daha önce soruldu (reddedildi/kapatıldı): "Ayarları aç".
  denied,
}

final notificationPermissionStatusProvider =
    FutureProvider.autoDispose<NotificationPermissionStatus>((ref) async {
      final push = ref.watch(pushServiceProvider);
      if (!push.isAvailable) return NotificationPermissionStatus.unavailable;
      if (await push.isPermissionGranted()) {
        return NotificationPermissionStatus.granted;
      }
      return ref.read(notificationPermissionStoreProvider).asked
          ? NotificationPermissionStatus.denied
          : NotificationPermissionStatus.notAsked;
    });

/// Uygulamanın sistem ayarları sayfasını açar; testte ezilir.
final appSettingsOpenerProvider = Provider<Future<bool> Function()>(
  (ref) => openAppSettings,
);
