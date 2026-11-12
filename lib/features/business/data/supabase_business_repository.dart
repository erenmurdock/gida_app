import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_not_connected_exception.dart';
import '../domain/business.dart';
import '../domain/business_application.dart';
import '../domain/business_member.dart';
import 'business_repository.dart';
import 'business_row_mapper.dart';

/// İşletme okumaları: yalnızca müşteri tarafı (`business_listings`).
///
/// Başvuru, panel ve üyelik tarafı henüz Supabase'e bağlı değil
/// (TODO(asama7)). Üyelik sorguları ([getMyBusinesses], [watchMyBusinesses])
/// boş liste döner: kullanıcı "işletmesiz" görünür ve Profil/işletme modu
/// çökmeden çalışır. Yazma ve özel alan okumaları
/// [SupabaseNotConnectedException] fırlatır.
class SupabaseBusinessRepository implements BusinessRepository {
  SupabaseBusinessRepository(this._client);

  final SupabaseClient _client;

  /// Postgres `invalid_text_representation`: id uuid değil (mock kalıntısı).
  static const _invalidUuid = '22P02';

  @override
  Future<Business?> getBusinessById(String id) async {
    try {
      final row = await _client
          .from('business_listings')
          .select(businessListingColumns)
          .eq('id', id)
          .maybeSingle();
      return row == null ? null : businessFromRow(row);
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) return null;
      rethrow;
    }
  }

  @override
  Future<List<Business>> getBusinessesByIds(Set<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _client
        .from('business_listings')
        .select(businessListingColumns)
        .inFilter('id', ids.toList());
    return [for (final row in rows) businessFromRow(row)];
  }

  // TODO(asama7): business_members üzerinden üye tarafı okuma.
  @override
  Future<Business?> getBusiness(String id) =>
      Future.error(const SupabaseNotConnectedException());

  // TODO(asama7): başvuru RPC'si.
  @override
  Future<Business> apply(String userId, BusinessApplication application) =>
      Future.error(const SupabaseNotConnectedException());

  // TODO(asama7): business_members okuması.
  @override
  Future<List<MyBusiness>> getMyBusinesses(String userId) async => const [];

  // TODO(asama7): business_members + Realtime.
  @override
  Stream<List<MyBusiness>> watchMyBusinesses(String userId) =>
      Stream.value(const []);

  // TODO(asama7): security definer RPC.
  @override
  Future<int> getNotifyFollowerCount(String businessId) =>
      Future.error(const SupabaseNotConnectedException());
}
