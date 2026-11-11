import '../../bag/domain/bag.dart';
import '../domain/bag_draft.dart';

/// İşletmenin kendi paketleri. Supabase'de `bags` tablosu; RLS ile yalnızca
/// `business_members` üyeleri yazar. Yalnızca `businessBagRepositoryProvider`
/// değiştirilir.
///
/// İşletme modu günde bir paket varsayar ("Bugünkü paketi aç"); aynı gün
/// ikinci paket açılamaz, adet artırılır.
abstract interface class BusinessBagRepository {
  /// Bugünkü paket; yoksa `null`. Birden fazla varsa en erken teslimli olan.
  Future<Bag?> getTodayBag(String businessId);

  /// Bugünkü paketi açar. Geçersizse `BagDraftException`, bugün zaten paket
  /// varsa `StateError`.
  Future<Bag> publishBag(String businessId, BagDraft draft);

  /// Paketi günceller. Adet satılmış adetten az olamaz
  /// (`BagDraftException`); kalan = adet − satılan.
  Future<Bag> updateBag(String bagId, BagDraft draft);

  /// Adedi [count] kadar artırır (kalan da aynı kadar artar). Supabase'de
  /// atomik `UPDATE bags SET adet = adet + n, kalan_adet = kalan_adet + n`.
  Future<Bag> addQuantity(String bagId, int count);

  /// Dünkü paketin bilgileri, saatleri bugüne taşınmış; dün paket yoksa
  /// `null`.
  Future<BagDraft?> copyYesterday(String businessId);
}

/// Taslak kurallara uymuyor (bkz. `validateBagDraft`).
class BagDraftException implements Exception {
  const BagDraftException(this.errors);

  final BagDraftErrors errors;
}
