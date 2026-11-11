import '../../bag/domain/bag.dart';

/// İşletme panelinde bugünkü paketin satış durumu.
enum BagSaleStatus {
  /// Rezervasyon açık ve satılacak paket var (teslim başlamış olabilir).
  yayinda('Yayında'),

  /// Rezervasyon süresi sürüyor ama hepsi satıldı.
  tukendi('Tükendi'),

  /// Teslim bitişine 30 dakikadan az kaldı; yeni rezervasyon alınmıyor.
  rezervasyonKapandi('Rezervasyon kapandı'),

  /// Teslim saati bitti.
  bitti('Bitti');

  const BagSaleStatus(this.label);

  final String label;
}

/// Öncelik: bitti > tükendi > rezervasyon kapandı > yayında. [now] ve
/// paketin saatleri aynı saatte (Türkiye saati, `clockProvider`) olmalıdır.
BagSaleStatus bagSaleStatus(Bag bag, DateTime now) {
  if (!now.isBefore(bag.pickupEnd)) return BagSaleStatus.bitti;
  if (bag.isSoldOut) return BagSaleStatus.tukendi;
  if (!bag.isReservationOpen(now)) return BagSaleStatus.rezervasyonKapandi;
  return BagSaleStatus.yayinda;
}
