import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Favoriye eklenen paket kimlikleri (şimdilik yalnızca bellekte tutulur).
final favoriteIdsProvider = NotifierProvider<FavoriteIds, Set<String>>(
  FavoriteIds.new,
);

class FavoriteIds extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String id) {
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
  }
}
