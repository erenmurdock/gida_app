import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_not_connected_exception.dart';
import '../../bag/data/bag_row_mapper.dart' show rowInt;
import '../domain/business.dart';
import '../domain/business_application.dart';
import '../domain/business_member.dart';
import 'business_repository.dart';
import 'business_row_mapper.dart';

/// İşletme okumaları: müşteri tarafı (`business_listings`) ve üye tarafı
/// (`my_businesses`, `business_follower_count` RPC'leri). Başvuru ([apply])
/// 7b-2'de bağlanacak; o zamana kadar [SupabaseNotConnectedException].
class SupabaseBusinessRepository implements BusinessRepository {
  SupabaseBusinessRepository(
    this._client, {
    this.pollInterval = const Duration(seconds: 30),
  });

  final SupabaseClient _client;

  /// Beklemede başvuru varken `my_businesses`'ın yoklanma aralığı.
  final Duration pollInterval;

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

  @override
  Future<Business?> getBusiness(String id) async =>
      (await getMyBusiness(id))?.business;

  @override
  Future<MyBusiness?> getMyBusiness(String id) async {
    try {
      final rows = await _myBusinesses({'p_business_id': id});
      return rows.isEmpty ? null : rows.first;
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) return null;
      rethrow;
    }
  }

  // TODO(asama7b2): başvuru RPC'si (`apply_business`).
  @override
  Future<Business> apply(String userId, BusinessApplication application) =>
      Future.error(const SupabaseNotConnectedException());

  /// Sunucu `auth.uid()` kullanır; [userId] yok sayılır.
  @override
  Future<List<MyBusiness>> getMyBusinesses(String userId) =>
      _myBusinesses(const {});

  /// Realtime YOK: `my_businesses` bir RPC'dir (tablo değil) ve Realtime için
  /// yayın kurulmadı. Üyelik/durum değişikliği nadirdir (başvuru → admin onayı
  /// SQL Editor'den). Bu yüzden: hemen oku; listede `beklemede` işletme
  /// varken [pollInterval]'da bir yokla ve liste değişince yay; bekleyen
  /// yoksa yoklama durur (panel çekip-yenile ve `myBusinessesProvider`
  /// yeniden kurulunca tazelenir). Okuma hatası akışı kapatmaz: önceki liste
  /// kalır, ilk okuma hatası ise akışa hata olarak verilir.
  @override
  Stream<List<MyBusiness>> watchMyBusinesses(String userId) {
    Timer? timer;
    List<MyBusiness>? last;
    late final StreamController<List<MyBusiness>> controller;

    Future<void> poll() async {
      try {
        final list = await getMyBusinesses(userId);
        if (controller.isClosed) return;
        if (last == null || !_sameList(last!, list)) {
          last = list;
          controller.add(list);
        }
        timer?.cancel();
        if (list.any((m) => m.business.status == BusinessStatus.beklemede)) {
          timer = Timer(pollInterval, poll);
        }
      } on Object catch (error, stack) {
        if (controller.isClosed) return;
        if (last == null) {
          controller.addError(error, stack);
        } else {
          // Geçici hata: yoklamaya devam (bekleyen vardı).
          timer?.cancel();
          timer = Timer(pollInterval, poll);
        }
      }
    }

    controller = StreamController<List<MyBusiness>>(
      onListen: poll,
      onCancel: () {
        timer?.cancel();
        timer = null;
      },
    );
    return controller.stream;
  }

  @override
  Future<int> getNotifyFollowerCount(String businessId) async {
    final count = await _client.rpc<dynamic>(
      'business_follower_count',
      params: {'p_business_id': businessId},
    );
    return rowInt(count);
  }

  Future<List<MyBusiness>> _myBusinesses(Map<String, dynamic> params) async {
    final rows = await _client.rpc<List<dynamic>>(
      'my_businesses',
      params: params,
    );
    return [
      for (final row in rows)
        myBusinessFromRow(Map<String, dynamic>.from(row as Map)),
    ];
  }

  /// Yoklama yalnızca anlamlı değişiklikte yayınlar (id, durum, rol).
  static bool _sameList(List<MyBusiness> a, List<MyBusiness> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].business.id != b[i].business.id ||
          a[i].business.status != b[i].business.status ||
          a[i].role != b[i].role) {
        return false;
      }
    }
    return true;
  }
}
