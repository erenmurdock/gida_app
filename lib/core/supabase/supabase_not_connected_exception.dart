/// Henüz Supabase'e bağlanmamış bir özellik `DATA_SOURCE=supabase` iken
/// çağrıldığında fırlatılır (sessizce mock'a düşülmez).
class SupabaseNotConnectedException implements Exception {
  const SupabaseNotConnectedException([
    this.message = "Bu özellik henüz Supabase'e bağlanmadı.",
  ]);

  final String message;

  @override
  String toString() => 'SupabaseNotConnectedException: $message';
}
