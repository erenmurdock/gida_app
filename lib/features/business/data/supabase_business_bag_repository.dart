import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/turkey_time.dart';
import '../../bag/data/bag_row_mapper.dart';
import '../../bag/domain/bag.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/bag_draft.dart';
import '../domain/bag_title.dart';
import '../domain/bag_write_exception.dart';
import 'business_bag_repository.dart';
import 'business_error_mapper.dart';

/// İşletmenin paketleri: `bags` tablosuna doğrudan yazma (RLS: yalnızca
/// `business_members`; sütun yetkileri açık), adet ekleme `add_bag_quantity`
/// RPC'siyle (atomik). Sunucu kuralları (`bags_business_rules` trigger'ı) GB008–
/// GB011 ile döner ve `BagWriteException` türlerine çevrilir. Okuma
/// `bag_listings` görünümünden (onaylı işletme).
///
/// İstemci doğrulaması ([validateBagDraft]) mock ile aynıdır; sunucu ayrıca
/// zorlar. "Günde 1 paket" sunucuda ZORLANMAZ: panel sınırı olarak burada
/// uygulanır ([publishBag] `StateError`).
class SupabaseBusinessBagRepository implements BusinessBagRepository {
  SupabaseBusinessBagRepository(this._client, {DateTime Function()? clock})
    : _clock = clock ?? turkeyNow;

  final SupabaseClient _client;
  final DateTime Function() _clock;

  static const _invalidUuid = '22P02';

  @override
  Future<Bag?> getTodayBag(String businessId) async {
    try {
      final rows = await _client
          .from('bag_listings')
          .select(bagListingColumns)
          .eq('business_id', businessId)
          .eq('bugun', true)
          .order('teslim_baslangic')
          .limit(1);
      return rows.isEmpty ? null : bagFromRow(rows.first);
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) return null;
      rethrow;
    }
  }

  @override
  Future<Bag> publishBag(String businessId, BagDraft draft) async {
    _validate(draft);
    if (await getTodayBag(businessId) != null) {
      throw StateError('Bugün zaten paket açılmış.');
    }
    return _guard(() async {
      final business = await _client
          .from('businesses')
          .select('kategori')
          .eq('id', businessId)
          .maybeSingle();
      if (business == null) throw const _NoRow();
      final category = BagCategory.values.byName(
        business['kategori'] as String,
      );
      final inserted = await _client
          .from('bags')
          .insert({
            'business_id': businessId,
            'baslik': bagTitleFor(category),
            ..._draftColumns(draft),
          })
          .select('id')
          .single();
      return _read(inserted['id'] as String);
    });
  }

  @override
  Future<Bag> updateBag(String bagId, BagDraft draft) async {
    final current = await _read(bagId);
    _validate(draft, soldCount: current.soldCount);
    return _guard(() async {
      final updated = await _client
          .from('bags')
          .update(_draftColumns(draft))
          .eq('id', bagId)
          .select('id');
      // RLS yazmayı reddetmezse bile satır yoksa 0 satır döner.
      if (updated.isEmpty) throw const _NoRow();
      return _read(bagId);
    });
  }

  @override
  Future<Bag> addQuantity(String bagId, int count) async {
    if (count < 1) throw ArgumentError.value(count, 'count', 'en az 1');
    return _guard(() async {
      await _client.rpc<dynamic>(
        'add_bag_quantity',
        params: {'p_bag_id': bagId, 'p_adet': count},
      );
      return _read(bagId);
    });
  }

  @override
  Future<BagDraft?> copyYesterday(String businessId) async {
    final today = _clock();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final rows = await _client
        .from('bags')
        .select(
          'aciklama, normal_fiyat, satis_fiyati, adet, teslim_baslangic, '
          'teslim_bitis, etiketler',
        )
        .eq('business_id', businessId)
        .eq('tarih', _dateText(yesterday))
        .order('teslim_baslangic')
        .limit(1);
    if (rows.isEmpty) return null;
    final row = rows.first;
    return BagDraft(
      description: (row['aciklama'] as String?) ?? '',
      quantity: rowInt(row['adet']),
      originalPrice: rowDouble(row['normal_fiyat']),
      price: rowDouble(row['satis_fiyati']),
      pickupStart: timestamptzToTurkey(row['teslim_baslangic']),
      pickupEnd: timestamptzToTurkey(row['teslim_bitis']),
      tags: {...?(row['etiketler'] as List?)?.cast<String>()},
    ).movedTo(today);
  }

  void _validate(BagDraft draft, {int soldCount = 0}) {
    final errors = validateBagDraft(draft, now: _clock(), soldCount: soldCount);
    if (!errors.isValid) throw BagDraftException(errors);
  }

  /// `bags` yazılabilir sütunları. `kalan_adet` ve `tarih` GÖNDERİLMEZ
  /// (trigger hesaplar; GRANT yazdırmaz). Saatler UTC.
  Map<String, dynamic> _draftColumns(BagDraft draft) => {
    'aciklama': draft.description.trim(),
    'normal_fiyat': draft.originalPrice,
    'satis_fiyati': draft.price,
    'adet': draft.quantity,
    'teslim_baslangic': fromTurkeyTime(draft.pickupStart).toIso8601String(),
    'teslim_bitis': fromTurkeyTime(draft.pickupEnd).toIso8601String(),
    'etiketler': BagTags.all.where(draft.tags.contains).toList(),
  };

  Future<Bag> _read(String bagId) async {
    try {
      final row = await _client
          .from('bag_listings')
          .select(bagListingColumns)
          .eq('id', bagId)
          .maybeSingle();
      if (row == null) throw const BagNotFoundForBusinessException();
      return bagFromRow(row);
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) throw const BagNotFoundForBusinessException();
      rethrow;
    }
  }

  /// Bilinen sunucu hatalarını istemci türüne çevirir; gerisi olduğu gibi.
  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on _NoRow {
      throw const BagNotFoundForBusinessException();
    } on PostgrestException catch (e) {
      if (e.code == _invalidUuid) throw const BagNotFoundForBusinessException();
      throw bagWriteExceptionFromPostgrest(e) ?? e;
    }
  }

  static String _dateText(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

/// Beklenen satır dönmedi (yok ya da RLS gizledi).
class _NoRow implements Exception {
  const _NoRow();
}
