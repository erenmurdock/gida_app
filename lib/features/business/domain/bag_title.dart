import '../../bag/domain/bag_category.dart';

/// Panelde paketin başlığı ("Sürpriz ekmek paketi"). `bags.baslik` henüz
/// formda sorulmadığı için kategoriden türetilir.
String bagTitleFor(BagCategory category) => switch (category) {
  BagCategory.firin => 'Sürpriz ekmek paketi',
  BagCategory.pastane => 'Sürpriz tatlı paketi',
  BagCategory.restoran => 'Sürpriz yemek paketi',
  BagCategory.market => 'Sürpriz market paketi',
  BagCategory.kafe => 'Sürpriz kafe paketi',
};
