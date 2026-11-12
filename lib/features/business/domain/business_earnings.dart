/// Bir kazanç kalemi (teslim edilenler ya da gelmeyenler): sipariş ve paket
/// sayısı, brüt tutar ve komisyon düşülmüş net tutar.
class EarningsLine {
  const EarningsLine({
    this.orderCount = 0,
    this.bagCount = 0,
    this.gross = 0,
    this.net = 0,
  });

  final int orderCount;
  final int bagCount;
  final double gross;
  final double net;
}

/// İşletmenin bir aydaki kazancı (`business_earnings`). Yalnızca ödemesi
/// alınmış (`odeme_durumu = alindi`) siparişler: teslim edilenler ve online
/// ödenip gelinmeyenler; iptaller sayılmaz. [month] ayın ilk günüdür.
class BusinessEarnings {
  const BusinessEarnings({
    required this.month,
    this.delivered = const EarningsLine(),
    this.noShow = const EarningsLine(),
  });

  final DateTime month;

  /// `teslim_edildi` siparişler.
  final EarningsLine delivered;

  /// Online ödenmiş ve gelinmemiş siparişler (para işletmeye ödenir).
  final EarningsLine noShow;

  double get gross => delivered.gross + noShow.gross;
  double get net => delivered.net + noShow.net;
  double get commission => gross - net;
}

/// Kazanç yalnızca işletme sahibine açıktır (GB003); çalışan okuyamaz.
class EarningsForbiddenException implements Exception {
  const EarningsForbiddenException();

  @override
  String toString() => 'EarningsForbiddenException';
}
