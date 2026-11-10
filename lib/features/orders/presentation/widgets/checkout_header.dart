import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../bag/presentation/widgets/circle_icon_button.dart';

/// "Siparişini onayla" başlığı ve kapat butonu.
class CheckoutHeader extends StatelessWidget {
  const CheckoutHeader({super.key, required this.onClose});

  /// `null` ise (ödeme sürerken) buton pasiftir.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Siparişini onayla',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        CircleIconButton(
          icon: Icons.close,
          tooltip: 'Kapat',
          backgroundColor: AppColors.background,
          onPressed: onClose,
        ),
      ],
    );
  }
}
