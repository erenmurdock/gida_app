import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../bag/presentation/widgets/circle_icon_button.dart';

/// Koyu kamera alanının üstü: geri, "Teslim et" başlığı ve fener.
class ScanTopBar extends StatelessWidget {
  const ScanTopBar({
    super.key,
    required this.onBack,
    required this.torchOn,
    required this.onToggleTorch,
  });

  final VoidCallback onBack;
  final bool torchOn;

  /// Fener kullanılamıyorsa `null` (buton pasif görünür).
  final VoidCallback? onToggleTorch;

  static final _buttonBackground = AppColors.onPrimary.withValues(alpha: 0.14);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          CircleIconButton(
            icon: Icons.arrow_back_ios_new,
            tooltip: 'Geri',
            onPressed: onBack,
            iconColor: AppColors.onPrimary,
            backgroundColor: _buttonBackground,
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Teslim et',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          CircleIconButton(
            icon: torchOn ? Icons.flashlight_off : Icons.flashlight_on,
            tooltip: torchOn ? 'Feneri kapat' : 'Feneri aç',
            onPressed: onToggleTorch,
            iconColor: onToggleTorch == null
                ? AppColors.onPrimary.withValues(alpha: 0.4)
                : AppColors.onPrimary,
            backgroundColor: torchOn ? AppColors.secondary : _buttonBackground,
          ),
        ],
      ),
    );
  }
}
