import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// 44px yuvarlak ikon butonu (varsayılan beyaz zemin).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor = AppColors.textPrimary,
    this.backgroundColor = AppColors.surface,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color iconColor;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: 20,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        icon: Icon(icon, color: iconColor),
      ),
    );
  }
}
