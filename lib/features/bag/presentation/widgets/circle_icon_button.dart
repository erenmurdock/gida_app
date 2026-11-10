import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Görsel üzerindeki 44px beyaz yuvarlak ikon butonu.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor = AppColors.textPrimary,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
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
