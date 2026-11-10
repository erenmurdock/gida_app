import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// İşletme adının baş harflerini gösteren 48px beyaz daire.
class BusinessAvatar extends StatelessWidget {
  const BusinessAvatar({super.key, required this.businessName});

  final String businessName;

  /// "Moda Fırını" → "MF", "Moda Manav & Market" → "MM".
  static String initialsOf(String name) {
    final letters = name
        .split(RegExp(r'\s+'))
        .where(
          (word) =>
              word.isNotEmpty &&
              RegExp(r'\p{L}', unicode: true).hasMatch(word[0]),
        )
        .take(2)
        .map((word) => word[0] == 'i' ? 'İ' : word[0].toUpperCase())
        .join();
    return letters.isEmpty ? '?' : letters;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
      ),
      child: Text(
        initialsOf(businessName),
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800),
      ),
    );
  }
}
