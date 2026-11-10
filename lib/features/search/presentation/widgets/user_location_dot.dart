import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Haritada kullanıcının konumu: açık halkalı mavi nokta.
class UserLocationDot extends StatelessWidget {
  const UserLocationDot({super.key});

  static const size = 36.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Konumun',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.userLocation.withValues(alpha: 0.2),
          shape: BoxShape.circle,
        ),
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.userLocation,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.surface, width: 3),
          ),
        ),
      ),
    );
  }
}
