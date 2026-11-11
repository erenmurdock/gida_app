import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/dashed_border.dart';

/// Kesik çizgili kutu: "Bugün paket yok" ve bildirim anahtarı.
class NoBagNotifyBox extends StatelessWidget {
  const NoBagNotifyBox({
    super.key,
    required this.notify,
    required this.onNotifyChanged,
  });

  final bool notify;
  final ValueChanged<bool> onNotifyChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DashedBorder(
      color: AppColors.divider,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bugün paket yok',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    'Paket çıkınca bildirim gelsin',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Semantics(
              label: 'Paket çıkınca bildirim gelsin',
              child: Switch(
                value: notify,
                onChanged: onNotifyChanged,
                activeThumbColor: AppColors.onPrimary,
                activeTrackColor: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
