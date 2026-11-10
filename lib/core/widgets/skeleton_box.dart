import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Yükleniyor durumunda içerik yerine gösterilen gri kutu.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 12,
  });

  final double? width;
  final double? height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.skeleton,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}
