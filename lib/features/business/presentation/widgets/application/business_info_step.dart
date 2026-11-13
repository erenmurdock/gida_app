import 'package:flutter/material.dart';

import '../../../../../core/utils/geo.dart';
import '../../../../../core/widgets/form_decoration.dart';
import '../../../../bag/domain/bag_category.dart';
import '../../../domain/application_exception.dart';
import '../../../domain/business_validators.dart';
import '../form_label.dart';
import '../select_chip.dart';
import 'location_picker_map.dart';

/// 1. adım: işletme adı, kategori, açık adres ve haritada konum.
class BusinessInfoStep extends StatelessWidget {
  const BusinessInfoStep({
    super.key,
    required this.name,
    required this.address,
    required this.category,
    required this.onCategoryChanged,
    required this.categoryError,
    required this.location,
    required this.onLocationChanged,
    this.fieldErrors = const {},
    this.onFieldEdited,
  });

  final TextEditingController name;
  final TextEditingController address;
  final BagCategory? category;
  final ValueChanged<BagCategory> onCategoryChanged;

  /// Devam'a basıldığında kategori seçilmemişse gösterilir.
  final String? categoryError;
  final GeoPoint location;
  final ValueChanged<GeoPoint> onLocationChanged;

  /// Sunucunun (GB005) reddettiği alanlar ve mesajları.
  final Map<ApplicationField, String> fieldErrors;

  /// Kullanıcı sunucunun reddettiği alanı değiştirince çağrılır.
  final ValueChanged<ApplicationField>? onFieldEdited;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: name,
          decoration: filledInputDecoration(
            label: 'İşletme adı',
            errorText: fieldErrors[ApplicationField.name],
          ),
          onChanged: (_) => onFieldEdited?.call(ApplicationField.name),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          validator: (value) =>
              BusinessValidators.required(value, 'İşletme adı'),
        ),
        const SizedBox(height: 20),
        const FormLabel('Kategori'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in BagCategory.values)
              SelectChip(
                label: value.label,
                selected: value == category,
                onTap: () => onCategoryChanged(value),
              ),
          ],
        ),
        if (categoryError case final error?) FormNote(error, isError: true),
        const SizedBox(height: 20),
        TextFormField(
          controller: address,
          decoration: filledInputDecoration(
            label: 'Açık adres',
            hint: 'Mahalle, cadde/sokak, no, ilçe',
            errorText: fieldErrors[ApplicationField.address],
          ),
          onChanged: (_) => onFieldEdited?.call(ApplicationField.address),
          minLines: 2,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          validator: (value) => BusinessValidators.required(value, 'Adres'),
        ),
        const SizedBox(height: 20),
        const FormLabel('Haritada konum'),
        LocationPickerMap(
          location: location,
          onChanged: (value) {
            onFieldEdited?.call(ApplicationField.location);
            onLocationChanged(value);
          },
        ),
        if (fieldErrors[ApplicationField.location] case final error?)
          FormNote(error, isError: true),
        const FormNote(
          'Müşteriler mesafeyi ve yol tarifini bu noktaya göre görür. '
          'Doğru yere dokunarak iğneyi taşı.',
        ),
      ],
    );
  }
}
