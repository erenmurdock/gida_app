import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Nane yeşili yuvarlak avatar, içinde baş harfler.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.initials, this.size = 60});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
        ),
        child: Text(
          initials,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppColors.onPrimary,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.36,
          ),
        ),
      ),
    );
  }
}
