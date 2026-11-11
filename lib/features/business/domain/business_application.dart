import '../../../core/utils/geo.dart';
import '../../bag/domain/bag_category.dart';

/// İşletme başvurusunda girilen bilgiler. [taxNumber] ve [iban] normalize
/// edilmiş olmalıdır (bkz. `BusinessValidators`).
class BusinessApplication {
  const BusinessApplication({
    required this.name,
    required this.category,
    required this.address,
    required this.location,
    required this.ownerName,
    required this.taxNumber,
    required this.iban,
  });

  final String name;
  final BagCategory category;
  final String address;
  final GeoPoint location;
  final String ownerName;
  final String taxNumber;

  /// Boşluksuz, büyük harf: "TR330006100519786457841326".
  final String iban;
}
