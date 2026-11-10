import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// "−  1  +" adet seçici. Sınırdaki buton soluk ve pasif görünür.
class QuantitySelector extends StatelessWidget {
  const QuantitySelector({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;

  /// `null` ise iki buton da pasiftir (ör. ödeme sürerken).
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final canDecrease = onChanged != null && value > min;
    final canIncrease = onChanged != null && value < max;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: Icons.remove,
            tooltip: 'Azalt',
            onPressed: canDecrease ? () => onChanged!(value - 1) : null,
          ),
          SizedBox(
            width: 32,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          _StepButton(
            icon: Icons.add,
            tooltip: 'Artır',
            onPressed: canIncrease ? () => onChanged!(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Material(
      color: enabled ? AppColors.surface : AppColors.transparent,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: 20,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        color: AppColors.textPrimary,
        disabledColor: AppColors.inactive.withValues(alpha: 0.5),
        icon: Icon(icon),
      ),
    );
  }
}
