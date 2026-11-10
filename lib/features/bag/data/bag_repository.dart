import '../domain/bag.dart';

/// Paket verisinin kaynağı. Supabase'e geçişte yeni bir uygulama yazılır ve
/// yalnızca `bagRepositoryProvider` değiştirilir.
abstract interface class BagRepository {
  /// Kullanıcının yakınındaki, satışta olan paketler.
  Future<List<Bag>> getNearbyBags();

  /// Tek bir paket; bulunamazsa `null`.
  Future<Bag?> getBagById(String id);
}
