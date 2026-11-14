import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/notification_providers.dart';
import 'widgets/notification_permission_sheet.dart';

/// Bağlamlı bildirim izni: ilk favori ya da ilk sipariş gibi anlarda çağrılır.
/// Açıklama sheet'i cihazda YALNIZCA BİR KEZ gösterilir (reddedene ve sheet'i
/// kapatana tekrar sorulmaz); kabul edilirse sistem izni istenir ve token
/// kaydedilir. Push yoksa (mock, iOS, testler) hiçbir şey yapmaz.
extension NotificationPermissionPrompt on WidgetRef {
  Future<void> maybeAskNotificationPermission(BuildContext context) async {
    final push = read(pushServiceProvider);
    if (!push.isAvailable) return;
    final store = read(notificationPermissionStoreProvider);
    final registration = read(pushRegistrationProvider);
    if (store.asked) return;
    // Bayrak, sheet'ten ÖNCE ve await'siz yazılır: art arda iki tetik tek
    // sheet açar; sheet kapatılırsa da tekrar sorulmaz.
    final marked = store.markAsked();
    try {
      await marked;
      if (await push.isPermissionGranted()) return;
      if (!context.mounted) return;
      final accepted = await showNotificationPermissionSheet(context);
      if (accepted != true) return;
      if (await push.requestPermission()) {
        await registration.sync();
      }
    } on Object catch (error) {
      debugPrint('Bildirim izni akışı başarısız: $error');
    }
  }
}
