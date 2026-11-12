import '../../bag/data/bag_row_mapper.dart';
import '../../bag/domain/bag_category.dart';
import '../../orders/domain/order.dart';
import '../../orders/domain/order_status.dart';
import '../domain/business_earnings.dart';

/// `business_order_listing` (`business_orders` RPC'si) satırı → [Order].
///
/// Sunucu yalnızca panelin ihtiyacını döndürür: teslim kodu, müşteri kimliği,
/// komisyon ve adres YOKTUR. Eksik alanlar nötr doldurulur ve panel bunları
/// okumaz: `pickupCode` boş, `customerId` boş, `commissionRate` 0, adres/konum
/// boş, kategori [placeholderCategory] (panel ikon çizmez).
///
/// Durum için `durum` DEĞİL `gorunen_durum` (bitişi geçmiş `odendi` →
/// `gelmedi`). `musteri_ad` sunucuda zaten kısa ("Deniz K."); yok/silinmiş
/// hesap → boş ad (panel "Müşteri" yazar). Saf fonksiyon.
Order businessOrderFromRow(
  Map<String, dynamic> row, {
  required String businessId,
  BagCategory placeholderCategory = BagCategory.restoran,
}) {
  final quantity = rowInt(row['adet']);
  final total = rowDouble(row['tutar']);
  return Order(
    id: row['id'] as String,
    bagId: row['bag_id'] as String,
    customerId: '',
    customerName: (row['musteri_ad'] as String?) ?? '',
    businessId: businessId,
    businessName: '',
    category: placeholderCategory,
    address: '',
    latitude: 0,
    longitude: 0,
    pickupStart: timestamptzToTurkey(row['teslim_baslangic']),
    pickupEnd: timestamptzToTurkey(row['teslim_bitis']),
    quantity: quantity,
    unitPrice: rowDouble(row['birim_fiyat']),
    totalPrice: total,
    originalTotal: total,
    commissionRate: 0,
    status: OrderStatus.fromDb(row['gorunen_durum'] as String),
    pickupCode: '',
    createdAt: timestamptzToTurkey(row['olusturma_zamani']),
    pickedUpAt: row['teslim_zamani'] == null
        ? null
        : timestamptzToTurkey(row['teslim_zamani']),
  );
}

/// `business_earnings_summary` satırı → [BusinessEarnings]. `ay` "YYYY-MM-DD"
/// (ayın ilk günü) metnidir; saat dilimi yoktur. Saf fonksiyon.
BusinessEarnings earningsFromRow(Map<String, dynamic> row) {
  final month = DateTime.parse(row['ay'] as String);
  return BusinessEarnings(
    month: DateTime(month.year, month.month),
    delivered: EarningsLine(
      orderCount: rowInt(row['teslim_siparis_sayisi']),
      bagCount: rowInt(row['teslim_paket_adedi']),
      gross: rowDouble(row['teslim_brut']),
      net: rowDouble(row['teslim_net']),
    ),
    noShow: EarningsLine(
      orderCount: rowInt(row['gelmedi_siparis_sayisi']),
      bagCount: rowInt(row['gelmedi_paket_adedi']),
      gross: rowDouble(row['gelmedi_brut']),
      net: rowDouble(row['gelmedi_net']),
    ),
  );
}
