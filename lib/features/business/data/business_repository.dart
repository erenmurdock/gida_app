import '../domain/business.dart';

/// İşletme verisinin kaynağı. Supabase'e geçişte yeni bir uygulama yazılır ve
/// yalnızca `businessRepositoryProvider` değiştirilir.
abstract interface class BusinessRepository {
  /// Tek işletme; bulunamazsa (veya onaylı değilse) `null`.
  Future<Business?> getBusinessById(String id);
}
