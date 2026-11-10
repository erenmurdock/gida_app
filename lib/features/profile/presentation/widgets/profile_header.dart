import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/skeleton_box.dart';
import '../../../bag/presentation/widgets/circle_icon_button.dart';
import '../../domain/app_user.dart';
import 'user_avatar.dart';

/// Avatar, ad soyad, "Ekim 2026'dan beri üye" ve düzenle butonu.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.user, required this.onEdit});

  final AppUser user;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        UserAvatar(initials: user.initials),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                Formatters.memberSince(user.memberSince),
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CircleIconButton(
          icon: Icons.edit_outlined,
          tooltip: 'Kişisel bilgileri düzenle',
          onPressed: onEdit,
        ),
      ],
    );
  }
}

/// Kullanıcı yüklenirken başlık yerine.
class ProfileHeaderSkeleton extends StatelessWidget {
  const ProfileHeaderSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        SkeletonBox(width: 60, height: 60, borderRadius: 30),
        SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 140, height: 20, borderRadius: 6),
            SizedBox(height: 8),
            SkeletonBox(width: 170, height: 14, borderRadius: 6),
          ],
        ),
      ],
    );
  }
}
