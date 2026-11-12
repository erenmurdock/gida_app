import '../domain/business.dart';
import '../domain/business_application.dart';
import '../domain/business_member.dart';

/// İşletme verisinin kaynağı. Supabase'e geçişte yeni bir uygulama yazılır ve
/// yalnızca `businessRepositoryProvider` değiştirilir.
abstract interface class BusinessRepository {
  /// Müşteri tarafı: onaylı tek işletme (yalnızca herkese açık alanlar);
  /// bulunamazsa veya onaylı değilse `null`.
  Future<Business?> getBusinessById(String id);

  /// Müşteri tarafı: verilen işletmelerden onaylı olanlar (tek sorgu); yok
  /// olan/onaysız id'ler sonuçta yer almaz.
  Future<List<Business>> getBusinessesByIds(Set<String> ids);

  /// İşletme tarafı: kullanıcının üyesi olduğu işletme, durumu ne olursa
  /// olsun. Üye değilse veya yoksa `null`. Komisyon, ücretsiz dönem, IBAN ve
  /// vergi no yalnızca sahibe gelir ([getMyBusiness] ile rol bilinir).
  Future<Business?> getBusiness(String id);

  /// [getBusiness] + kullanıcının o işletmedeki rolü (panelde sahip/çalışan
  /// farkı için). Üye değilse veya yoksa `null`.
  Future<MyBusiness?> getMyBusiness(String id);

  /// Başvuru yapar: işletme `beklemede` oluşturulur, [userId] `sahip` olur.
  /// Supabase'de tek bir RPC (`businesses` + `business_members` aynı
  /// transaction'da). Onay admin panelinden gelir.
  Future<Business> apply(String userId, BusinessApplication application);

  /// Kullanıcının üyesi olduğu işletmeler (her durumda).
  Future<List<MyBusiness>> getMyBusinesses(String userId);

  /// [getMyBusinesses]'ın canlı hâli: önce güncel liste, sonra her
  /// değişiklikte (ör. başvuru onaylanınca) yenisi. Mock'ta değişiklik akışı;
  /// Supabase'de Realtime YOK: beklemede işletme varken yoklama.
  Stream<List<MyBusiness>> watchMyBusinesses(String userId);

  /// İşletmeyi favorileyip bildirimi açık tutan kişi sayısı (yeni paket
  /// bildirimi gidecekler). Supabase'de `security definer` RPC; işletme
  /// kimlerin favorilediğini göremez, yalnızca sayıyı görür.
  Future<int> getNotifyFollowerCount(String businessId);
}
