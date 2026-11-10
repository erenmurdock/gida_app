import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';

/// "60 ₺ öde" butonu; işlem sürerken yükleniyor göstergesi gösterir.
class PayButton extends StatelessWidget {
  const PayButton({
    super.key,
    required this.amount,
    required this.loading,
    required this.onPressed,
  });

  final double amount;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: FilledButton(
        // Yüklenirken tekrar basılamaz ama dolu renk korunur.
        onPressed: loading ? () {} : onPressed,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        child: loading
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.onPrimary,
                  semanticsLabel: 'Ödeme yapılıyor',
                ),
              )
            : Text('${Formatters.price(amount)} öde'),
      ),
    );
  }
}
