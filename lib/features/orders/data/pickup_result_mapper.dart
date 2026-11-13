import '../../bag/data/bag_row_mapper.dart';
import '../../bag/domain/bag_category.dart';
import '../domain/order.dart';
import '../domain/order_status.dart';
import '../domain/pickup_exception.dart';

/// `verify_pickup` dönüş satırı (`pickup_result`) → teslim edilen [Order] ya da
/// [PickupException]. Sunucu reddi HATA olarak değil `sonuc` alanında döner
/// (bkz. CLAUDE.md "İşletme RPC'leri"). Saf fonksiyon.
///
/// `sonuc` → istisna: `kod_bulunamadi` → [PickupCodeNotFoundException]
/// (`kalan_deneme` ile; hakkın bittiği denemede `kilit_bitis` de doludur ve
/// [PickupLockedException] olur), `kilitli` → [PickupLockedException],
/// `baska_isletme`, `bugun_degil`, `iptal`, `zaten_teslim`, `suresi_gecti`,
/// `erken` ([PickupTooEarlyException], siparişle birlikte). Bilinmeyen `sonuc`
/// → [FormatException].
Order orderFromPickupResult(
  Map<String, dynamic> row, {
  required String businessId,
}) {
  final result = row['sonuc'] as String?;
  switch (result) {
    case 'teslim_edildi':
      return _order(row, businessId);
    case 'kod_bulunamadi':
      final until = _lockUntil(row);
      if (until != null) throw PickupLockedException(until: until);
      final left = row['kalan_deneme'];
      throw PickupCodeNotFoundException(
        remainingAttempts: left == null ? null : rowInt(left),
      );
    case 'kilitli':
      // Sunucu `kilit_bitis` her zaman doldurur; yoksa kilit en az bir
      // pencere sürer, ama süreyi uydurmayız.
      final until = _lockUntil(row);
      if (until == null) throw const FormatException('kilit_bitis yok');
      throw PickupLockedException(until: until);
    case 'baska_isletme':
      throw const PickupWrongBusinessException();
    case 'bugun_degil':
      throw const PickupNotTodayException();
    case 'iptal':
      throw const PickupCancelledException();
    case 'zaten_teslim':
      throw AlreadyPickedUpException(
        pickedUpAt: row['teslim_zamani'] == null
            ? null
            : timestamptzToTurkey(row['teslim_zamani']),
      );
    case 'suresi_gecti':
      throw PickupExpiredException(
        pickupEnd: timestamptzToTurkey(row['teslim_bitis']),
      );
    case 'erken':
      throw PickupTooEarlyException(order: _order(row, businessId));
    default:
      throw FormatException('Bilinmeyen verify_pickup sonucu: $result');
  }
}

DateTime? _lockUntil(Map<String, dynamic> row) =>
    row['kilit_bitis'] == null ? null : timestamptzToTurkey(row['kilit_bitis']);

/// Dönen satır yalnızca teslim özetine yeter: kod, müşteri kimliği, adres ve
/// komisyon yoktur; eksik alanlar nötr doldurulur (`business_orders` ile aynı
/// yaklaşım). `createdAt` sunucudan gelmez; teslim başlangıcı konur.
Order _order(Map<String, dynamic> row, String businessId) {
  final quantity = rowInt(row['adet']);
  final total = rowDouble(row['tutar']);
  final start = timestamptzToTurkey(row['teslim_baslangic']);
  return Order(
    id: row['order_id'] as String,
    bagId: row['bag_id'] as String,
    customerId: '',
    customerName: (row['musteri_ad'] as String?) ?? '',
    businessId: businessId,
    businessName: '',
    category: BagCategory.restoran,
    address: '',
    latitude: 0,
    longitude: 0,
    pickupStart: start,
    pickupEnd: timestamptzToTurkey(row['teslim_bitis']),
    quantity: quantity,
    unitPrice: quantity == 0 ? total : total / quantity,
    totalPrice: total,
    originalTotal: total,
    commissionRate: 0,
    status: OrderStatus.fromDb(row['durum'] as String),
    pickupCode: '',
    createdAt: start,
    pickedUpAt: row['teslim_zamani'] == null
        ? null
        : timestamptzToTurkey(row['teslim_zamani']),
  );
}
