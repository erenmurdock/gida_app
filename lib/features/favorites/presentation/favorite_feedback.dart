import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notifications/presentation/notification_permission_prompt.dart';
import '../data/favorites_failure.dart';
import 'providers/favorites_providers.dart';

/// Favori işlemini yapar; başarısız olursa (iyimser güncelleme zaten geri
/// alınmıştır) nedenini SnackBar ile gösterir.
extension FavoriteFeedback on WidgetRef {
  Future<void> toggleFavoriteWithFeedback(
    BuildContext context,
    String businessId,
  ) => _reportAdded(
    context,
    businessId,
    () => read(favoritesProvider.notifier).toggle(businessId),
  );

  Future<void> setFavoriteWithFeedback(
    BuildContext context,
    String businessId,
    bool favorite,
  ) => _reportAdded(
    context,
    businessId,
    () => read(favoritesProvider.notifier).setFavorite(businessId, favorite),
  );

  Future<void> setNotifyWithFeedback(
    BuildContext context,
    String businessId,
    bool notify,
  ) => _report(
    context,
    () => read(favoritesProvider.notifier).setNotify(businessId, notify),
  );

  /// [_report] + işletme favorideyse bağlamlı bildirim izni (bir kez sorulur).
  Future<void> _reportAdded(
    BuildContext context,
    String businessId,
    Future<void> Function() action,
  ) async {
    final failed = await _report(context, action);
    if (failed || !context.mounted) return;
    if (read(favoritesProvider).value?.containsKey(businessId) ?? false) {
      await maybeAskNotificationPermission(context);
    }
  }

  /// Başarısızsa true döner.
  Future<bool> _report(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await action();
      return false;
    } on FavoritesFailure catch (e) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
      return true;
    }
  }
}
