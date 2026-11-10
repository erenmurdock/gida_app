import '../domain/active_order.dart';
import '../domain/bag.dart';

/// Keşfet ekranının veri kaynağı. Supabase'e geçişte yeni bir uygulama
/// yazılır ve yalnızca `bagRepositoryProvider` değiştirilir.
abstract interface class BagRepository {
  /// Kullanıcının yakınındaki, satışta olan paketler.
  Future<List<Bag>> getNearbyBags();

  /// Teslim alınmayı bekleyen sipariş; yoksa `null`.
  Future<ActiveOrder?> getActiveOrder();
}
