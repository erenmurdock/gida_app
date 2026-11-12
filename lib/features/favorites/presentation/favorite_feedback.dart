import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/favorites_failure.dart';
import 'providers/favorites_providers.dart';

/// Favori işlemini yapar; başarısız olursa (iyimser güncelleme zaten geri
/// alınmıştır) nedenini SnackBar ile gösterir.
extension FavoriteFeedback on WidgetRef {
  Future<void> toggleFavoriteWithFeedback(
    BuildContext context,
    String businessId,
  ) => _report(
    context,
    () => read(favoritesProvider.notifier).toggle(businessId),
  );

  Future<void> setFavoriteWithFeedback(
    BuildContext context,
    String businessId,
    bool favorite,
  ) => _report(
    context,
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

  Future<void> _report(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await action();
    } on FavoritesFailure catch (e) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
