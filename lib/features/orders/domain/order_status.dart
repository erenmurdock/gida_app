/// Sipariş durumu. [dbValue], `orders.durum` sütunundaki değerdir.
enum OrderStatus {
  odendi('odendi'),
  teslimEdildi('teslim_edildi'),
  iptalMusteri('iptal_musteri'),
  iptalIsletme('iptal_isletme'),
  gelmedi('gelmedi');

  const OrderStatus(this.dbValue);

  final String dbValue;

  static OrderStatus fromDb(String value) =>
      values.firstWhere((status) => status.dbValue == value);

  bool get isCancelled =>
      this == OrderStatus.iptalMusteri || this == OrderStatus.iptalIsletme;
}
