import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Favori kartındaki işletme bazlı "paket çıkınca bildirim" zili (44px
/// dokunma alanı). Açıkken dolu nane zil, kapalıyken üstü çizili pasif zil.
class FavoriteBellButton extends StatelessWidget {
  const FavoriteBellButton({
    super.key,
    required this.notify,
    required this.onChanged,
  });

  final bool notify;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: notify
          ? 'Paket çıkınca bildirimi kapat'
          : 'Paket çıkınca bildirimi aç',
      onPressed: () => onChanged(!notify),
      iconSize: 22,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      icon: Icon(
        notify ? Icons.notifications_active : Icons.notifications_off_outlined,
        color: notify ? AppColors.primary : AppColors.inactive,
      ),
    );
  }
}
