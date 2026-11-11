import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Kamera alanında, kamera kullanılamadığında gösterilir. İzin
/// reddedildiyse ayarları açan buton vardır. Elle kod girişi her durumda
/// alttaki panelde çalışır.
class CameraUnavailableMessage extends StatelessWidget {
  const CameraUnavailableMessage({
    super.key,
    required this.permissionDenied,
    required this.onOpenSettings,
  });

  final bool permissionDenied;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            permissionDenied
                ? Icons.no_photography_outlined
                : Icons.videocam_off,
            size: 48,
            color: AppColors.secondary,
          ),
          const SizedBox(height: 12),
          Text(
            permissionDenied ? 'Kamera izni gerekli' : 'Kamera açılamadı',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.onPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            permissionDenied
                ? 'QR okutmak için ayarlardan kamera iznini aç. '
                      'Kodu aşağıdan elle de girebilirsin.'
                : 'Kodu aşağıdan elle girebilirsin.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.onPrimary.withValues(alpha: 0.8),
            ),
          ),
          if (permissionDenied) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onOpenSettings,
              style: FilledButton.styleFrom(minimumSize: const Size(44, 48)),
              icon: const Icon(Icons.settings_outlined, size: 20),
              label: const Text('Ayarları aç'),
            ),
          ],
        ],
      ),
    );
  }
}
