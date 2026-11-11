import '../../bag/domain/bag.dart';

/// İşletmenin "Paket aç / düzenle" formundaki paket bilgileri. Teslim
/// saatleri bugünün tarihiyle tutulur.
class BagDraft {
  const BagDraft({
    required this.description,
    required this.quantity,
    required this.originalPrice,
    required this.price,
    required this.pickupStart,
    required this.pickupEnd,
    this.tags = const {},
  });

  /// Mevcut paketin bilgileri (düzenleme veya dünkü paketi kopyalama).
  factory BagDraft.fromBag(Bag bag) => BagDraft(
    description: bag.description,
    quantity: bag.totalCount,
    originalPrice: bag.originalPrice,
    price: bag.price,
    pickupStart: bag.pickupStart,
    pickupEnd: bag.pickupEnd,
    tags: {...bag.tags},
  );

  final String description;

  /// Toplam paket adedi (`bags.adet`).
  final int quantity;
  final double? originalPrice;
  final double? price;
  final DateTime pickupStart;
  final DateTime pickupEnd;
  final Set<String> tags;

  /// Müşterinin göreceği indirim yüzdesi; fiyatlar geçersizse `null`.
  int? get discountPercent {
    final original = originalPrice;
    final sale = price;
    if (original == null || sale == null || original <= 0) return null;
    if (sale <= 0 || sale >= original) return null;
    return ((original - sale) / original * 100).round();
  }

  /// Rezervasyonun kapandığı an (teslim bitişinden 30 dk önce).
  DateTime get reservationDeadline => pickupEnd.subtract(Bag.reservationCutoff);

  /// Ücretsiz iptalin son anı (teslim başlangıcından 2 saat önce).
  DateTime get cancellationDeadline =>
      pickupStart.subtract(Bag.freeCancellationWindow);

  BagDraft copyWith({
    String? description,
    int? quantity,
    double? Function()? originalPrice,
    double? Function()? price,
    DateTime? pickupStart,
    DateTime? pickupEnd,
    Set<String>? tags,
  }) => BagDraft(
    description: description ?? this.description,
    quantity: quantity ?? this.quantity,
    originalPrice: originalPrice != null ? originalPrice() : this.originalPrice,
    price: price != null ? price() : this.price,
    pickupStart: pickupStart ?? this.pickupStart,
    pickupEnd: pickupEnd ?? this.pickupEnd,
    tags: tags ?? this.tags,
  );

  /// Saatleri [day] gününe taşır (dünkü paketi bugüne kopyalarken).
  BagDraft movedTo(DateTime day) {
    DateTime onDay(DateTime time) =>
        DateTime(day.year, day.month, day.day, time.hour, time.minute);
    return copyWith(
      pickupStart: onDay(pickupStart),
      pickupEnd: onDay(pickupEnd),
    );
  }
}

/// Formdaki alan hataları; hepsi `null` ise taslak geçerlidir.
class BagDraftErrors {
  const BagDraftErrors({
    this.description,
    this.quantity,
    this.originalPrice,
    this.price,
    this.time,
  });

  final String? description;
  final String? quantity;
  final String? originalPrice;
  final String? price;
  final String? time;

  bool get isValid =>
      description == null &&
      quantity == null &&
      originalPrice == null &&
      price == null &&
      time == null;
}

/// Paket taslağı kuralları. [soldCount]: düzenlenen paketin satılmış adedi;
/// toplam adet bunun altına düşürülemez.
BagDraftErrors validateBagDraft(
  BagDraft draft, {
  required DateTime now,
  int soldCount = 0,
}) {
  final original = draft.originalPrice;
  final price = draft.price;
  return BagDraftErrors(
    description: draft.description.trim().isEmpty
        ? 'Pakette genelde ne olduğunu kısaca yaz.'
        : null,
    quantity: draft.quantity < 1
        ? 'En az 1 paket olmalı.'
        : draft.quantity < soldCount
        ? '$soldCount paket satıldı; adet bundan az olamaz.'
        : null,
    originalPrice: original == null || original <= 0
        ? 'Normal değeri gir.'
        : null,
    price: price == null || price <= 0
        ? 'Satış fiyatını gir.'
        : original != null && original > 0 && price >= original
        ? 'Satış fiyatı normal değerden düşük olmalı.'
        : null,
    time: !draft.pickupEnd.isAfter(draft.pickupStart)
        ? 'Bitiş saati başlangıçtan sonra olmalı.'
        : !draft.pickupEnd.isAfter(now)
        ? 'Bitiş saati şu andan sonra olmalı.'
        : null,
  );
}
