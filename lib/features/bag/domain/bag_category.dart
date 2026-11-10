/// İşletme / paket kategorisi. Adlar veritabanındaki değerlerle aynıdır.
enum BagCategory {
  firin('Fırın'),
  pastane('Pastane'),
  restoran('Restoran'),
  market('Market'),
  kafe('Kafe');

  const BagCategory(this.label);

  /// Arayüzde ve aramada kullanılan Türkçe ad.
  final String label;
}
